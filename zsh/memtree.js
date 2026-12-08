// Snapshot of every process's memory, grouped by app, written as a dekit project into the working directory: one
// folder per app (systemd scope/service, named from its .desktop file), one task per process that prints its numbers
// and full command line. Run by `memtree` (60-functions.zsh), which then opens the dekit TUI on it.
// PSS/USS need smaps_rollup, which other users' processes (root services) don't let us read: those show RSS only.

const HOME = std.env.get("HOME");
const DESKTOP_DIRS = [
  `${HOME}/.local/share/applications`,
  `${HOME}/.local/share/flatpak/exports/share/applications`,
  "/var/lib/flatpak/exports/share/applications",
  "/var/lib/snapd/desktop/applications",
  "/usr/share/applications",
];

const h = (kb) => (kb >= 1048576 ? `${(kb / 1048576).toFixed(1)}G` : kb >= 1024 ? `${(kb / 1024).toFixed(0)}M` : `${kb}K`);
const field = (text, name) => Number(text.match(new RegExp(`^${name}:\\s+(\\d+)`, "m"))?.[1] ?? 0);
const safe = (s) => s.replace(/[^A-Za-z0-9._-]+/g, "-").replace(/^-+|-+$/g, "").slice(0, 22) || "x";
const pad = (s, n) => String(s).padStart(n);
const read = (path) => std.fs.read(path).catch(() => null);

// app-flatpak-com.google.Chrome-123.scope → com.google.Chrome; app-gnome-org.gnome.Resources-9.scope → org.gnome.Resources
function unitToId(unit) {
  return unit
    .replace(/\\x([0-9a-f]{2})/gi, (_, x) => String.fromCharCode(parseInt(x, 16)))
    .replace(/(-\d+)?\.scope$|(@[^.]*)?\.service$|\.slice$/, "")
    .replace(/^app-((flatpak|gnome|snap)-)?|^(app-)?dbus-:[\d.]+-/, ""); // launcher prefix only on app-* units (not flatpak-session-helper)
}

const desktopNames = new Map();
async function displayName(id) {
  if (!desktopNames.has(id)) {
    let name = null;
    for (const dir of DESKTOP_DIRS) {
      const text = await read(`${dir}/${id}.desktop`);
      name = text?.match(/^Name=(.+)$/m)?.[1];
      if (name) break;
    }
    desktopNames.set(id, name);
  }
  return desktopNames.get(id);
}

const procs = [];
for (const pid of (await std.fs.readDir("/proc")).filter((e) => /^\d+$/.test(e))) {
  if (Number(pid) === std.process.pid) continue;
  const [status, cgroup, cmdline, smaps] = await Promise.all(
    ["status", "cgroup", "cmdline", "smaps_rollup"].map((f) => read(`/proc/${pid}/${f}`)),
  );
  if (!status || !cmdline) continue; // kernel thread (empty cmdline) or already exited
  const unit = cgroup?.trim().split("/").reverse().find((s) => /\.(scope|service)$/.test(s)) ?? cgroup?.trim().split("/").pop() ?? "?";
  procs.push({
    pid: Number(pid),
    ppid: field(status, "PPid"),
    comm: status.match(/^Name:\s+(.*)$/m)[1],
    uid: field(status, "Uid"),
    threads: field(status, "Threads"),
    cmd: cmdline.replace(/\0+$/, "").replaceAll("\0", " "),
    unit,
    readable: smaps !== null,
    rss: smaps ? field(smaps, "Rss") : field(status, "VmRSS"),
    pss: smaps ? field(smaps, "Pss") : 0,
    uss: smaps ? field(smaps, "Private_Clean") + field(smaps, "Private_Dirty") : 0,
    swap: smaps ? field(smaps, "Swap") : field(status, "VmSwap"),
  });
}
const byPid = new Map(procs.map((p) => [p.pid, p]));

// group by app id, so an app's several scopes (Chrome's sandboxed renderers, VS Code's two) land in one folder
const groups = new Map();
for (const p of procs) {
  const id = unitToId(p.unit);
  if (!groups.has(id)) groups.set(id, { id, procs: [] });
  groups.get(id).procs.push(p);
}
const sum = (ps, k) => ps.reduce((s, p) => s + p[k], 0);
for (const g of groups.values()) {
  g.procs.sort((a, b) => b.pss - a.pss || b.rss - a.rss);
  g.readable = g.procs.some((p) => p.readable);
  g.size = g.readable ? sum(g.procs, "pss") : sum(g.procs, "rss");
  g.name = (await displayName(g.id)) ?? `${g.procs[0].comm}_${g.id}`;
}
const sorted = [...groups.values()].sort((a, b) => b.readable - a.readable || b.size - a.size);

// smallest first: a long table scrolls in the pane, so the biggest rows and the header end up next to the totals
const table = (rows, total, nLabel, label) => {
  const line = (r) => `${pad(r.pss, 7)} ${pad(r.uss, 7)} ${pad(r.rss, 7)} ${pad(r.swap, 7)}  ${pad(r.n, 7)}  ${r.label}`;
  const head = line({ pss: "PSS", uss: "USS", rss: "RSS", swap: "Swap", n: nLabel, label });
  return [head, ...rows.map(line).reverse(), head, line(total)].join("\n");
};
const totals = (ps) =>
  Object.fromEntries(["pss", "uss", "rss", "swap"].map((k) => [k, ps.some((p) => p.readable) || k === "rss" || k === "swap" ? h(sum(ps, k)) : "-"]));

await std.fs.rm("out", { recursive: true }).catch(() => {});
await std.fs.mkdir("out");
const yaml = ["tasks:"];
const task = async (key, text) => {
  const file = `out/${yaml.length}.txt`;
  await std.fs.write(file, `${text}\n`);
  yaml.push(`  ${key}:`, `    type: job`, `    autostart: true`, `    cmd: ["cat", "${file}"]`);
};

await task(
  "overview",
  `All processes by app, PSS order (RSS for apps whose memory only root can read)\n\n` +
    table(
      sorted.map((g) => ({ ...totals(g.procs), n: g.procs.length, label: g.name })),
      { ...totals(procs), n: procs.length, label: "total" },
      "procs",
      "App",
    ),
);

const used = new Set();
for (const g of sorted) {
  let folder = `${h(g.size)}${g.readable ? "" : "-rss"}_${safe(g.name)}`;
  while (used.has(folder)) folder += "_";
  used.add(folder);
  yaml.push(`  ${folder}/:`, `    collapsed: true`);
  await task(
    `${folder}/summary`,
    `${g.name}  (${g.id})\nunits: ${[...new Set(g.procs.map((p) => p.unit))].join(", ")}\n\n` +
      table(
        g.procs.map((p) => ({ ...totals([p]), n: p.pid, label: p.comm })),
        { ...totals(g.procs), n: g.procs.length, label: "total" },
        "pid",
        "Process",
      ),
  );
  for (const p of g.procs) {
    const parent = byPid.get(p.ppid);
    const t = totals([p]);
    await task(
      `${folder}/${h(p.readable ? p.pss : p.rss)}_${p.pid}_${safe(p.comm)}`,
      `${p.comm}   pid ${p.pid}   ${g.name}\n\n` +
        `PSS ${t.pss}   USS ${t.uss}   RSS ${t.rss}   Swap ${t.swap}${p.readable ? "" : "   (owned by uid " + p.uid + ": PSS/USS need root)"}\n` +
        `parent ${p.ppid} (${parent?.comm ?? "?"})   threads ${p.threads}   unit ${p.unit}\n\n` +
        `${p.cmd}`,
    );
  }
}
await std.fs.write("dekit.yaml", `${yaml.join("\n")}\n`);
std.log(`memtree: ${procs.length} processes in ${groups.size} groups`);
