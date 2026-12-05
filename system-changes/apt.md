# Packages and apt

**stonking-proposed pin** · manual

Why: `do-release-upgrade --proposed` left it behind. It does nothing because no source lists `stonking-proposed`, but
it would take every proposed update if one did.

```sh
# /etc/apt/preferences.d/proposed-updates
Package: *
Pin: release a=stonking-proposed
Pin-Priority: 500
# undo: sudo rm /etc/apt/preferences.d/proposed-updates
```
