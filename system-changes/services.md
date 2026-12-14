# Services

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
