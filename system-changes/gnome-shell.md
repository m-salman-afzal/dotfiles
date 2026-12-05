# GNOME Shell and extensions

**Weather: Faisalabad as a detached location** · manual

Why: libgweather only knows 7 Pakistani cities, so Weather and the shell calendar can't find Faisalabad by search.

```sh
dconf write /org/gnome/Weather/locations \
  "[(uint32 2, <('Faisalabad', '', false, [(0.54835976169634237, 1.2754709093941881)], [(0.55064652698889038, 1.297540789771874)])>)]"
```
