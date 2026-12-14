#* refresh the `mise bootstrap` package list from what is installed. apt: manual minus apt/ignore.list (what came
#  with this install isn't re-declared for the next one) and minus apt.toml's absent (blocked) debs. flatpak: apps, system or user scope. snap: minus bases, snapd and every snap another
#  one names as default-provider (snapd pulls those in by itself), with channel/classic
{
  print '#* Generated daily by zsh/sync/mise.zsh from the installed packages: hand edits are overwritten.'
  print '#* Hand-declared packages go in apt.toml.'
  print '[bootstrap.packages]'
  apt-mark showmanual | LC_ALL=C sort | LC_ALL=C comm -23 - $HOME/dotfiles/apt/ignore.list \
    | LC_ALL=C comm -23 - <(awk -F'"' '/^"apt:.*= { state = "absent" }/ { sub("apt:", "", $2); print $2 }' \
      $HOME/dotfiles/.config/mise/conf.d/apt.toml | LC_ALL=C sort) \
    | sed 's/.*/"apt:&" = "latest"/'
  flatpak list --app --columns=application,installation \
    | awk '{ print "\"" ($2 == "user" ? "flatpak-user" : "flatpak") ":" $1 "\" = \"latest\"" }' | LC_ALL=C sort
  #  Tracking is track/risk[/branch]; only a non-stable risk becomes a channel (myna is edge-only)
  snap list | awk 'NR == FNR { split($2, p, ":"); skip[p[1]]; next }
    FNR > 1 && $NF !~ /base|snapd/ && !($1 in skip) {
      split($4, t, "/"); opts = ""
      if (t[2] != "" && t[2] != "stable") opts = "channel = \"" t[1] "/" t[2] "\""
      if ($NF ~ /classic/) opts = opts (opts == "" ? "" : ", ") "classic = true"
      print "\"snap:" $1 "\" = " (opts == "" ? "\"latest\"" : "{ " opts " }")
    }' <(grep -h 'default-provider:' /snap/*/current/meta/snap.yaml) -
} > $HOME/dotfiles/.config/mise/conf.d/packages.toml
