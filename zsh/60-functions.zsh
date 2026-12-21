killPort() {
  sudo kill -9 $(lsof -t -i :"$1")
}

# Run a command in a memory-capped cgroup. next dev peaks ~8G warm / >11G on a
# cold .next; without a cap the pressure lands on systemd-oomd, which kills the
# swap-heaviest cgroup in the session — whichever browser has been open longest,
# not the process that caused it. Usage: devcap pnpm dev
devcap() {
  systemd-run --user --scope -p MemoryMax=11G -p MemorySwapMax=0 --collect -- "$@"
}

# smem -t -k -P without smem: Swap/USS/PSS/RSS per process whose command line matches a pgrep -f pattern, sorted by
# PSS, with totals. PSS splits shared pages between sharers (real RAM); RSS counts them once per process, like btop;
# USS is what quitting the process frees. Usage: pss zen
pss() {
  local p pids=($(pgrep -f -- "$1"))  # -f: Firefox/Zen rename child processes ("Web Content"), so names miss them
  pids=(${pids:#($$|$PPID)})  # a `zsh -c 'pss zen'` caller has the pattern in its own command line
  (( $#pids )) || { echo "pss: no process matches '$1'" >&2; return 1; }
  for p in $pids; do
    # ENVIRON, not -v: awk -v would mangle backslashes in the command line
    CMD=$(tr '\0' ' ' </proc/$p/cmdline 2>/dev/null) awk -v pid=$p -v user=$(stat -c %U /proc/$p 2>/dev/null) '
      /^Rss:/ {r = $2} /^Pss:/ {s = $2} /^Private_(Clean|Dirty):/ {u += $2} /^Swap:/ {w = $2}
      END {if (r != "") printf "%s\t%s\t%d\t%d\t%d\t%d\t%s\n", pid, user, w, u, s, r, ENVIRON["CMD"]}
    ' /proc/$p/smaps_rollup 2>/dev/null
  done | sort -t$'\t' -k5,5n | awk -F'\t' '
    function h(k) { return k >= 1048576 ? sprintf("%.1fG", k / 1048576) : k >= 1024 ? sprintf("%.1fM", k / 1024) : k "K" }
    BEGIN {printf "%8s %-8s %-36s %8s %8s %8s %8s\n", "PID", "User", "Command", "Swap", "USS", "PSS", "RSS"}
    {printf "%8s %-8s %-36.36s %8s %8s %8s %8s\n", $1, $2, $7, h($3), h($4), h($5), h($6); w += $3; u += $4; s += $5; r += $6; n++}
    END {printf "%s\n%8d %-8s %-36s %8s %8s %8s %8s\n", "--------------------------------------------------------------------------------------", n, "", "", h(w), h(u), h(s), h(r)}'
}

# Every process's memory grouped by app in the dekit TUI: a folder per app (sorted by PSS), a task per process showing its
# numbers and full command line, plus a swap view of what fills swap. A snapshot (memtree.js); rerun to refresh. The runner is stopped when the TUI quits.
memtree() {
  local dir=$HOME/.cache/memtree
  mkdir -p $dir && (cd $dir && dekit $HOME/dotfiles/zsh/memtree.js) || return
  dekit -C $dir runner stop &>/dev/null  # a runner left over from a killed terminal would keep the old snapshot
  dekit -C $dir up >/dev/null && dekit -C $dir attach
  dekit -C $dir runner stop &>/dev/null  # q in the TUI already stops it; detach (C-a d) leaves it running
}

# remove all files/folder from current and children dirs
rmrf() {
  rm -rf ./**/$1
}

# cycle-sink: toggle laptop speakers <-> headphones.
# On UCM cards (e.g. skl_hda_dsp) Speaker and Headphones are mutually
# exclusive card *profiles*, so we switch the profile, not just the sink.
# Card and profile names are auto-detected, so this is machine-portable.
# GNOME shortcut Shift+Super+O runs: zsh -ic cycle-sink
cycle-sink() {
  emulate -L zsh
  local want label icon card profile sink i
  if pactl list short sinks | grep -q Headphones; then
    want=Speaker label="Speakers" icon=audio-speakers-symbolic
  else
    want=Headphones label="Headphones" icon=audio-headphones-symbolic
  fi

  card=$(pactl list cards | awk -v w="$want" '
    /^\tName: / { name = $2 }
    /^\t\t/ && index($0, w) { print name; exit }')
  profile=$(pactl list cards | sed -n "s/^\t\t\(HiFi ([^)]*${want}[^)]*)\): .*/\1/p" | head -1)
  if [[ -z $card || -z $profile ]]; then
    notify-send -t 2500 "Audio Output" "no card with a $want profile found"
    return 1
  fi

  pactl set-card-profile "$card" "$profile" || return 1

  # profile switch recreates the sink asynchronously — wait for it
  for i in {1..20}; do
    sink=$(pactl list short sinks | awk -v w="$want" 'index($2, w) { print $2; exit }')
    [[ -n $sink ]] && break
    sleep 0.1
  done
  if [[ -z $sink ]]; then
    notify-send -t 2500 "Audio Output" "$want sink never appeared"
    return 1
  fi

  pactl set-default-sink "$sink"
  pactl list short sink-inputs | awk '{print $1}' | while read -r si; do
    pactl move-sink-input "$si" "$sink"
  done

  notify-send -a "Audio Output" -i "$icon" -t 2000 "Audio Output" "$label"
}

#* System update: snap, flatpak, apt and mise tools in parallel in a `dekit mprocs` TUI (mise tool `dekit`) — sidebar
#  of jobs, select one for its live output; Ctrl+A focuses a pane to answer a prompt, q quits. dekit runs whole
#  under sudo because each pane is its own pty and sudo tickets are per-tty, so a `sudo -v` up front wouldn't carry.
#  Progress-Fancy=0: dpkg's bottom progress bar sets a scroll region, and dekit keeps no scrollback while one is set.
#  mise drops back to $USER (expanded here, before sudo) so tools land in ~/.local/share/mise, not root's.
#  Updates only: autoremove, clean and unused flatpak runtimes are bigBangCleanup's (45-cleanup.zsh).
function uu {
  sudo "$(mise which dekit)" mprocs --names snap,flatpak,apt,mise \
    'snap refresh' \
    'flatpak update -y' \
    'apt update && apt -o Dpkg::Progress-Fancy=0 upgrade -y' \
    "sudo -u $USER mise upgrade"
}

#* gh's API calls go through the Vyro VPN for Vyro-ai repos (origin remote, or an argument naming the org); git is covered by .config/git/vyro-vpn.gitconfig (system-changes/network.md)
gh() { [[ $(git remote get-url origin 2>/dev/null) == *[:/]Vyro-ai/* || "$*" == *Vyro-ai* ]] && local -x HTTPS_PROXY=socks5h://10.200.0.2:1080; command gh "$@"; }
