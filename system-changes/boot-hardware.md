# Boot, kernel, hardware

**GRUB: menu shown for 10 s** · manual

Why (inferred): the menu lets you boot the previous kernel when a new one breaks something.

```sh
# /etc/default/grub
GRUB_TIMEOUT_STYLE=menu
GRUB_TIMEOUT=10
sudo update-grub
# undo: GRUB_TIMEOUT_STYLE=hidden, GRUB_TIMEOUT=0, sudo update-grub
```

**inotify limits raised** · bootstrap `system.toml`

Why: VS Code, Next/Turbopack and other file watchers run out of inotify watches (`ENOSPC`) on the defaults.

```sh
# /etc/sysctl.d/99-inotify.conf
fs.inotify.max_user_watches=524288
fs.inotify.max_user_instances=1024
```
