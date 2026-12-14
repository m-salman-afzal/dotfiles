#* refresh the `mise bootstrap` package list from what is installed. apt: every manual package, ignore.list
#  included, because `mise bootstrap packages prune --manager apt` removes whatever isn't declared; apt/blocked.list
#  becomes absent entries. flatpak: apps, system or user scope. snap: minus bases, snapd and snap/ignore.list, with
#  channel/classic
{
  print '#* Generated daily by zsh/sync/mise.zsh from the installed packages: hand edits are overwritten.'
  print '#* Hand-declared packages go in apt.toml.'
  print '[bootstrap.packages]'
  apt-mark showmanual | LC_ALL=C sort | LC_ALL=C comm -23 - $HOME/dotfiles/apt/blocked.list \
    | sed 's/.*/"apt:&" = "latest"/'
  sed 's/.*/"apt:&" = { state = "absent" }/' $HOME/dotfiles/apt/blocked.list
  flatpak list --app --columns=application,installation \
    | awk '{ print "\"" ($2 == "user" ? "flatpak-user" : "flatpak") ":" $1 "\" = \"latest\"" }' | LC_ALL=C sort
  #  Tracking is track/risk[/branch]; only a non-stable risk becomes a channel (myna is edge-only)
  snap list | awk 'NR == FNR { skip[$1]; next }
    FNR > 1 && $NF !~ /base|snapd/ && !($1 in skip) {
      split($4, t, "/"); opts = ""
      if (t[2] != "" && t[2] != "stable") opts = "channel = \"" t[1] "/" t[2] "\""
      if ($NF ~ /classic/) opts = opts (opts == "" ? "" : ", ") "classic = true"
      print "\"snap:" $1 "\" = " (opts == "" ? "\"latest\"" : "{ " opts " }")
    }' $HOME/dotfiles/snap/ignore.list -
} > $HOME/dotfiles/.config/mise/conf.d/packages.toml
