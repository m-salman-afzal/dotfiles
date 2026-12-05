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
