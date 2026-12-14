# What this is

Personal dotfiles for one Ubuntu 26.04 / GNOME laptop, linked into `$HOME` and the machine rebuilt from scratch by
`mise bootstrap` (`.config/mise/conf.d/`). No build or test suite: verify with `zsh -n <file>` / `bash -n <file>`
(+ `shellcheck` and `shfmt -l` for the bash scripts; shfmt takes its style from `.editorconfig`), then a new shell.

## System changes ledger

`system-changes/` lists the hacks and workarounds on this machine: `/etc` edits, disabled/masked units,
udev/sysctl rules, flatpak overrides and permissions, patched or hand-edited app files, anything done because the
stock setup didn't work. Not plain app installs that work as expected, and not settings changed in an app's own UI. One file per category; `system-changes/README.md` is the index (a new category = a new file
+ a row there). Any change you make or find gets an entry in its category file in the same turn: one bold line (what ·
status), a `Why:` line, then a code block with the exact commands/config and `# undo` lines. Present state only, no
dates or history; undoing or losing a change deletes its entry. Don't record such changes anywhere else.
The exception is what `.config/mise/conf.d/` sets up: it is recorded only there, the why in the hook's `description`
(printed by `mise bootstrap`), or in a `#*` comment for files, services, sources, packages and users, which take no
`description` (mise warns "unknown field" and ignores it). Current state only, never what it replaced.

## Links

- `[dotfiles]` in `.config/mise/conf.d/dotfiles.toml` lists every symlink into this repo; a new file to link needs a
  line there (`mise dot apply`, or the next `mise bootstrap`). `mise dot diff` shows what isn't applied.
- `~/.zshrc`, `~/.gitconfig`, `~/.icons`, `~/.poshthemes`, `~/.vscode/settings.json` and most of
  `~/.config/*` are symlinks into this repo. The Edit tool refuses symlinks — edit the file under `~/dotfiles/`.
- `.config/autostart/` is one folder symlink, so login entries that apps write themselves land in the repo too.
- `~/.config/mise` links to `.config/mise`, made by `mise bootstrap --config-dir`, not by `[dotfiles]`.
- Never link `~/.config/gtk-{3,4}.0`: ChromaLeon and AppManager rewrite `gtk.css` themselves, and relative
  symlinks dangle inside flatpak sandboxes, so flatpaks lose the accent colour.

## Generated vs hand-maintained

`zsh/80-sync-dotfiles.zsh` runs on the first interactive shell of the day (stdin must be a tty; stamp
`~/.cache/dotfiles-last-sync`), regenerates the files below, stages EVERYTHING in the repo, and asks before committing
"updated config" and pushing. `.githooks/pre-push` touches the stamp, so any push counts as that day's sync, and
`.githooks/pre-commit` runs `betterleaks` on the staged diff, so a staged secret fails the commit and the sync asks again next shell
(`dotfiles.toml`'s post-dotfiles hook sets `core.hooksPath`; on a clone made another way run `git config core.hooksPath .githooks`). So:
uncommitted changes always end up in the next sync prompt — don't leave experiments in the repo.

Each kind below is refreshed by its own `zsh/sync/<kind>.zsh` (gnome, appimage, mise), which 80 sources
inside its function between the daily gate and the commit prompt — so they share its scope (`local`, extendedglob), and
`.zshrc`'s `zsh/*.zsh` glob never loads them on their own. A new tracked kind = a new file there.

| Generated (hand-edits are overwritten daily) | Source | Hand-maintained input |
|---|---|---|
| `appimage/apps.list` | AppManager's `installations.json`: `name<TAB>source` per app | — |
| `appimage/custom.json` | AppManager's `custom.json`, entries sorted by name | — |
| `gnome/extensions.list` | `ls ~/.local/share/gnome-shell/extensions` | — |
| `gnome/extensions.dconf` | `dconf dump /org/gnome/shell/extensions/`, private keys stripped by an awk filter | — |
| `gnome/{input-sources,media-keys,wm-keybindings,shell-keybindings}.dconf` | `dconf dump` | — |
| `.config/mise/conf.d/packages.toml` | `apt-mark showmanual` − ignore list − `apt.toml`'s blocked debs, flatpaks, snaps | `apt/ignore.list` |

- All lists are `LC_ALL=C` sorted; `comm` breaks otherwise. Keep hand-edited lists sorted the same way.
- `packages.toml` is what `mise bootstrap` installs: the debs chosen on purpose, never this
  install's baseline in `apt/ignore.list` (kernel/hardware/encryption metas, `ubuntu-desktop` vs `-minimal`), which
  differs per machine. A deb from `ignore.list` that a new machine needs goes in `apt.toml`. So never run
  `mise bootstrap packages prune --manager apt`: it would uninstall the baseline. `apt/markAuto.sh` keeps
  its debs manual. To drop an apt package from `packages.toml`, add
  it to `apt/ignore.list` — deleting the line is undone by the next sync. A package that is really a dependency is better
  `sudo apt-mark auto <pkg>`: it leaves both files and becomes autoremovable. `apt/markAuto.sh` does that in bulk and never uninstalls anything.
- Blocked debs (a Flatpak replaces them) are `{ state = "absent" }` entries in `apt.toml`; the
  `/etc/apt/preferences.d/blocked-debs` pin reads them back from that file (Tera `exec`), so the list lives once. Only
  Recommends belong there — pinning a hard Depends blocks `ubuntu-desktop`. Check:
  `apt-cache rdepends --installed --no-recommends --no-suggests <pkg>`.
- `extensions.dconf` holds every key under `/org/gnome/shell/extensions/`, including uninstalled extensions'. To drop
  one: `dconf reset -f /org/gnome/shell/extensions/<dir>/`. A new extension that stores private data (devices, window
  titles, history) needs a line in the awk filter in `zsh/sync/gnome.zsh`.
- snaps: every installed one except bases, snapd and default-providers (content snaps like `gnome-46-2404`, which
  snapd installs with the snap that names them). snapd records no install reason, so Canonical's preinstalled apps
  (`snap-store`, `firmware-updater`, …) are declared too: a no-op on a fresh Ubuntu, where they already are. A runtime
  no snap uses any more (left after its app was removed) shows up here: `sudo snap remove` it.

## Shell

- `.zshrc` sources `zsh/*.zsh` in numeric order: 10 env/PATH, 20 zinit plugins + oh-my-posh, 30 options, 40 aliases,
  45 cleanup (one space-reclaim command per tool + `bigBangCleanup`, which asks y/N for each in turn), 50 git, 60 functions, 70 `mise activate`, 80 daily sync (+ `zsh/sync/*.zsh`), 81 monthly dircolors refresh.
- Aliases (40) must load before functions that use them (50/60): zsh expands aliases at parse time.
- In 20: plugins that extend `fpath` before `compinit`, fzf-tab right after it, autosuggestions/syntax-highlighting
  last. fzf is a mise tool.
- `ls` is aliased to `ls -la --color` — code that parses `ls` output uses `command ls`.
- `(#q…)` glob qualifiers need EXTENDED_GLOB, which is off. Wrap them in `() { emulate -L zsh -o extendedglob; … }`
  like 80/81 do — with the option off the pattern is a literal string and `[[ -n … ]]` is silently always true.
- `zsh -i` sources the whole config; the sync fires only with a tty on stdin. Test syntax with `zsh -n` instead.

## Tools: mise

- mise (apt package, vendor repo via `extrepo enable mise`) owns node, bun, pnpm, rust, neovim and the CLIs (`npm:`
  tools, `cargo:du-dust`, oh-my-posh, gh, rclone, fastfetch, dekit, betterleaks, shellcheck, shfmt), pinned in `.config/mise/config.toml`.
  New CLI → `mise use -g <tool>`, never a PATH line in `zsh/10-env.zsh`. `auto_install = false`: tools install only
  through `mise install`/`mise up`/`mise bootstrap`, never as a side effect of `mise exec` or a shim.
- Neovim is `aqua:neovim/neovim` (the official release tarball), named explicitly: plain `neovim` resolves to a vfox
  plugin.
- PATH order: 10 puts the mise shims on PATH (`mise activate --shims`) because 20 runs `oh-my-posh init` before 70's
  full `mise activate`. oh-my-posh's init bakes its versioned install path into the shell, so after `mise up` prunes the
  old version, open shells lose the prompt — `exec zsh`.
- mise's `rust` drives rustup: toolchains in `~/.rustup`, `cargo install`ed bins in `~/.cargo/bin`, which
  `mise activate` already puts on PATH. Components are listed in `config.toml`.
- `PNPM_HOME` (in 10) is only where `pnpm add -g` puts bins; pnpm itself is mise's.
- `mise self-update` is refused on the apt build — upgrade mise with apt, tools with `mise up`. Zsh completions
  (`~/.zsh/completions/_mise`, `_gh`) are generated by `system.toml`'s post-tools hook, not linked; that dir is on FPATH from 10.

## Bootstrap (`.config/mise/conf.d/`, `initSystem/`)

`initSystem/initMise.sh` sets up a fresh machine: SSH keys (new, or the old `~/.ssh` from a folder or over SSH from
the old PC) → wait for GitHub → mise from its apt repo → `mise bootstrap
--from <this repo> --config-dir .config/mise`, which clones to `~/dotfiles` and links `~/.config/mise` here.
Everything else is one file per area, all hand-written except `packages.toml` (table above):

| File | Declares |
|---|---|
| `apt.toml` | apt sources, debs outside `packages.toml` (vim, jq, zsh, docker-ce, code), blocked debs + their pin, openlogi .deb, editor alternative |
| `flatpak.toml` | flatpak remotes |
| `system.toml` | `/etc/sysctl.d/99-inotify.conf`, the wl-copy shim, the `input` group, login shell, zsh completions |
| `trim.toml` | stock services off, kdump purge, apport off, GNOME Software's search provider off |
| `dotfiles.toml` | `[settings] dotfiles.*`, the `[dotfiles]` links, the repo's git hooks |
| `desktop.toml` | `initAppImage.sh`, `initGnomeExtension.sh` once (mise has no AppImage or GNOME-extension manager) |

- mise merges every `conf.d/*.toml`. Hooks of one phase from several files all run, in file-name order; a new area is
  a new file, and an existing hook phase can be declared again in it.
- Check this machine with `mise bootstrap plan` and `mise bootstrap --dry-run` (`--dry-run` prints hooks, runs none).
- `initMise.sh` keeps working under `curl | bash`: its `read`s use `</dev/tty`, and `ssh` needs `-n`.
- On a fresh machine flatpak arrives in the run's apt pass, after mise skipped the flatpak entries, so `initMise.sh`
  runs `mise bootstrap --only packages` again. A new flatpak remote goes in `flatpak.toml`.
- Declared apt sources are `mise-<name>.sources`; `apt.toml` removes the per-vendor files first, since two
  files for one repo with different `Signed-By` break `apt update`. A new third-party deb needs its source there.
- `/etc` files can't be links: they are `[bootstrap.files]` (`/etc/sysctl.d/99-inotify.conf` in `system.toml`,
  the blocked-debs pin in `apt.toml`). Not dpkg-owned; don't "clean them up".
- `/usr/local/bin/wl-copy` is a root-owned copy of `usr-local-bin/wl-copy`. Inside Ghostty and VS Code terminals it
  sends copies as OSC 52, because the real wl-copy steals focus on GNOME (no data-control protocol) and makes the
  window blink. Edit the repo file, then `mise bootstrap --only files`. Not dpkg-owned; don't "clean it up".
- `.profile`/`.bashrc` are not in the repo: zsh is the login shell, so the distro defaults stay.
- AppImages live in `~/Applications`, managed by AppManager (itself an AppImage, `~/.local/bin/app-manager`). An
  `apps.list` source is what AppManager uses to update the app: the custom update link, else the AppImage's embedded
  zsync info, else its update link. An app with none gets an empty source and `initAppImage.sh` skips it — give it a
  custom update link in AppManager. Don't link AppManager's `custom.json`: it saves by rename, which replaces a symlink.
- GNOME's own launches (custom keybindings, autostart `Exec`/`TryExec`) don't have `~/.local/bin` on PATH, so they
  call `/home/satop/Applications/<Name>` by full path. AppImages ship no systemd/D-Bus units: never `DBusActivatable=true`.

## Defaults

- Editor: `EDITOR`/`VISUAL=nvim` in `zsh/10-env.zsh`, `core.editor = nvim` in `.gitconfig`; sudo strips env, so
  `apt.toml` sets the system `editor` alternative to vim for visudo/sudoedit.
- Terminal: Ghostty AppImage (pkgforge-dev's build, through AppManager, which writes the
  `com.mitchellh.ghostty.desktop` entry). Ctrl+Alt+T is the custom keybinding in `gnome/media-keys.dconf` (the stock
  `terminal` key is empty) and the autostart entry, both by full path; apps that ask for a terminal go through
  `xdg-terminal-exec`, which reads the linked `.config/xdg-terminals.list`. The AppImage gives its shells `TERMINFO`
  inside its mount, which sudo strips, so `initAppImage.sh` copies `xterm-ghostty` to `/etc/terminfo`. If Ctrl+V
  ever types a raw ^V after an update, that's the bundled-GTK bug that once kept this a deb (the PPA's
  `ppa:mkasberg/ghostty-ubuntu` is the fallback).

## Removing software

A package with no apt reverse deps is not necessarily unused: GNOME extensions call host binaries apt can't see (e.g.
`cava` ← dynamic-music-pill, soundbar). Before removing a "leaf" package, grep `~/.local/share/gnome-shell/extensions`
for it.

## Conventions

- Section comments use a `#*` prefix.
- Commits are SSH-signed with `~/.ssh/gitCommitSigningKey.pub` (path hardcoded in `.gitconfig`; `initMise.sh`
  creates or copies in exactly that file; new keys' GitHub titles are `<user>-<host>-<auth|signing>-key-<id>`).
- Single-user repo: force-pushing rewritten history is fine.
