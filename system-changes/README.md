# System changes

The hacks and workarounds on this machine today: config that is modified, overridden or patched because the stock
setup didn't work or didn't fit. One file per category. Each entry is
one bold line, a `Why:` line, then the code for what is in place. `Why (inferred)` means the reason was never
written down and is a best guess. Undo steps are the `# undo` lines.

| File | Covers |
|---|---|
| [boot-hardware.md](boot-hardware.md) | GRUB, sysctl |
| [services.md](services.md) | systemd units disabled/masked/enabled, apport, unattended upgrades, AppArmor |
| [apt.md](apt.md) | apt pins |
| [network.md](network.md) | Vyro VPN netns (`vyro-vpn`) |
| [bluetooth-audio.md](bluetooth-audio.md) | BlueZ |
| [gnome-shell.md](gnome-shell.md) | dconf tweaks |
| [gtk-flatpak.md](gtk-flatpak.md) | gtk.css, global flatpak overrides |
| [apps.md](apps.md) | per-app hacks (wl-copy shim, Ghostty terminfo, Gradia screenshots, Zen mod, Claude Code) |

- Only what is true now: no dates, no history (git has it). Log a change in its category file when you make it;
  when it is undone or overwritten, delete its entry. A new category gets a
  new file and a row above.
- Status tags:
  - `bootstrap`: an `initSystem/` script recreates it.
  - `manual`: a fresh install loses it.
- Not listed: apps that were simply installed and work as expected (the generated lists and `initSystem/` cover
  those), extension dconf and keybindings, stowed files, and settings changed through an app's own UI.
