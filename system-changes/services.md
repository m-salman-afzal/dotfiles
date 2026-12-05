# Services

**Stock services off** · bootstrap `initTrim.sh`

Why: nothing on this laptop uses them, and they cost RAM and boot time. apport's autoreport unpacks core dumps into
the tmpfs `/tmp` and has OOM-killed the desktop. docker at boot costs 0.8 s and 240 MB; the socket starts it on first
use. GNOME Software's search provider starts its whole daemon (270 MB) on every overview search. kdump-tools is not
installed.

```sh
sudo systemctl disable --now apport-autoreport.timer apport-autoreport.path apport-forward.socket
sudo systemctl mask --now whoopsie.service whoopsie.path
sudo systemctl disable docker.service && sudo systemctl enable docker.socket
sudo systemctl disable --now ModemManager.service cups.service cups.socket cups.path cups-browsed.service
sudo systemctl disable --now motd-news.timer ua-timer.timer
gsettings set org.gnome.desktop.search-providers disabled "[..., 'org.gnome.Software.desktop']"
# /etc/default/apport
enabled=0
```

**Unattended upgrades off** · manual

Why (inferred): updates happen by hand (`apt upgrade` or Software Updater), so nothing restarts services or swaps
libraries mid-session.

```sh
# /etc/apt/apt.conf.d/10periodic
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::AutocleanInterval "0";
APT::Periodic::Unattended-Upgrade "0";
# undo: sudo dpkg-reconfigure -plow unattended-upgrades
```

**bwrap AppArmor profiles in complain mode** · manual

Why (inferred): complain mode lets unprivileged bwrap create user namespaces. Sandboxed tools such as Chrome for
Testing, AppImages and dev containers need that under Ubuntu's userns restriction.

```sh
# /etc/apparmor.d/bwrap-userns-restrict, both profile lines
profile bwrap /usr/bin/bwrap flags=(attach_disconnected, complain, mediate_deleted) {
profile unpriv_bwrap flags=(attach_disconnected, complain, mediate_deleted) {
# undo: remove "complain, " from both, sudo apparmor_parser -r /etc/apparmor.d/bwrap-userns-restrict
```
