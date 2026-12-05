# GTK, theming, flatpak

**gtk-3.0 CSS: libadwaita-style message dialogs** · manual

Why: Electron message boxes (and every other GTK3 message dialog) would look like old GTK3 next to libadwaita apps.

```css
/* ~/.config/gtk-3.0/gtk.css, above the ChromaLeon block */
messagedialog.csd.background, messagedialog .titlebar { background-color: @dialog_bg_color; }
/* … rest of the messagedialog rules … */
```

**Global flatpak overrides: GTK config, icons, cursor theme** · manual

Why: flatpaks need the host `gtk.css` (accent colour, dark mode) and the Bibata cursor and icon themes, and a stray
`GTK_THEME` would override all of that.

```sh
flatpak override --user --filesystem=xdg-config/gtk-3.0 --filesystem=xdg-config/gtk-4.0 --unset-env=GTK_THEME --env=GTK_THEME=
sudo flatpak override --filesystem=xdg-config/gtk-3.0 --filesystem=xdg-config/gtk-4.0 \
  --filesystem=/home/satop/.icons --filesystem=/home/satop/.themes \
  --unset-env=GTK_THEME --env=GTK_THEME= --env=ICON_THEME=Bibata-Modern-Ice
# undo: flatpak override [--user] --reset   (drops every global key)
```
