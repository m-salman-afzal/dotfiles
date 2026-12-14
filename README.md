# dotfiles

Personal dotfiles management

## New PC bootstrap

```sh
curl -fsSL https://raw.githubusercontent.com/m-salman-afzal/dotfiles/main/initSystem/initMise.sh -o /tmp/initMise.sh \
  && bash /tmp/initMise.sh
```

`initSystem/initMise.sh` sets up the two SSH keys (auth + commit signing): new ones, named
`<user>-<host>-<auth|signing>-key-<id>` so GitHub titles never clash, or your old `~/.ssh` copied from a folder (USB
stick, backup) or straight from the old PC over SSH. It prints new keys with their GitHub title and waits until GitHub
accepts the auth key, then installs mise from its apt repo, then runs `mise bootstrap` from this repo, which clones it to `~/dotfiles`
and applies `.config/mise/conf.d/`:

- **packages.toml** (generated): the apt packages you installed (Ubuntu's own baseline, listed in
  `apt/ignore.list`, is left out), every flatpak, and every snap except the runtimes snapd pulls in itself.
- **apt.toml**: apt sources (myna PPA, mise, docker, VS Code), openlogi's GitHub-release .deb, the blocked debs
  (stock apps that Flatpaks replace: removed, and pinned so they can't come back), vim as the system `editor`.
- **flatpak.toml**: the flathub and ladybird remotes.
- **system.toml**: `/etc/sysctl.d/99-inotify.conf` (file watchers hit `ENOSPC` on the defaults), the
  `/usr/local/bin/wl-copy` OSC 52 shim (stops the focus-steal blink on copy), the `input` group, zsh as the login shell
  and its completions.
- **trim.toml**: stock Ubuntu pieces a laptop doesn't need (apport/whoopsie, kdump, ModemManager, cups, motd-news,
  ua-timer, docker at boot, GNOME Software's search provider).
- **dotfiles.toml**: the symlinks into `$HOME`, the repo's git hooks.
- **desktop.toml**: `initSystem/initAppImage.sh` (AppManager + every AppImage in `appimage/apps.list`) and, on the
  first run only, `initSystem/initGnomeExtension.sh` (extensions from `gnome/extensions.list` + their saved settings).

Every tool in `.config/mise/config.toml` is installed in the same run.

Preview a run on an existing machine with `mise bootstrap --dry-run` or `mise bootstrap plan`.

The lists and settings dumps are refreshed automatically by the daily sync in `zsh/80-sync-dotfiles.zsh` (one refresher per kind in `zsh/sync/`), so they always reflect
the current machine.

What `mise bootstrap` changes on the machine (`/etc` files, disabled services, …) is explained next to its entry in
`.config/mise/conf.d/`. Everything else changed by hand (flatpak overrides, GRUB, the VPN, …) is recorded, with undo
steps, in `system-changes/` (one file per category).
