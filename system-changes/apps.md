# Apps

**wl-copy shim: OSC 52 in Ghostty, VS Code and tmux terminals** · bootstrap `system.toml`

Why: GNOME has no data-control protocol, so the real wl-copy grabs focus to set the clipboard, and the window blinks
on every copy from Claude Code, turbo or nvim. Claude Code starts it detached (no controlling tty), so the shim
writes to the parent's pts; tmux only when `set-clipboard on` (Aggregor's tmux.conf). It skips the clipboard
write when Claude Code calls it: Claude Code sends its own OSC 52, and Mutter 51.0 silently drops a second write from the
same keypress, which leaves Ghostty pasting stale text (fixed upstream in Mutter 51.1).

```sh
sudo install -m 755 ~/dotfiles/usr-local-bin/wl-copy /usr/local/bin/wl-copy
```

**Ghostty AppImage: xterm-ghostty terminfo in /etc/terminfo** · bootstrap `initAppImage.sh`

Why: the AppImage hands `xterm-ghostty` only to its own shells, through `TERMINFO` pointing inside its FUSE mount,
and sudo strips `TERMINFO`; Ubuntu's ncurses-term ships `ghostty` but not `xterm-ghostty`. Without this copy,
`sudo nano`/`sudo less` inside Ghostty fail with "unknown terminal type".

```sh
cd "$(mktemp -d)" && ~/Applications/Ghostty --appimage-extract share/terminfo/x/xterm-ghostty > /dev/null
sudo install -Dm644 squashfs-root/share/terminfo/x/xterm-ghostty /etc/terminfo/x/xterm-ghostty
# undo
sudo rm /etc/terminfo/x/xterm-ghostty && sudo rmdir /etc/terminfo/x
```

**Screenshots: Gradia on F8 instead of Flameshot** · bootstrap `initGnomeExtension.sh` (`gnome/media-keys.dconf`)

Why: on GNOME Wayland, apps that capture without GNOME's screenshot UI (Flameshot as Flatpak, deb or snap) go through
the portal, and the Shell paints a full-screen white flash for them with no setting to turn it off (gnome-shell#3866).
Gradia's `--screenshot` asks the portal for an interactive capture: GNOME's own screenshot UI, no flash, and the shot
opens in Gradia's editor.

```sh
# Settings → Keyboard → Custom Shortcuts
name='gradia screenshot'  command='flatpak run be.alexandervanhee.gradia --screenshot'  binding='F8'
```

**Zen mod "Sidebar Expand on Hover" installed by hand** · manual

Why: the Zen theme store repo is archived, so the built-in updater never brings mod updates.

```sh
# ~/.var/app/app.zen_browser.zen/.zen/<profile>/chrome/zen-themes/<mod id>/
chrome.css  preferences.json      # the author's current files; store copy kept as chrome.css.store-1.0.0
# to update: overwrite both from upstream, then toggle the mod off/on
```

**Claude Code workarounds** · manual (`~/.claude`, not in this repo)

Why: agent-browser daemons never exit on their own without an idle timeout. VS Code's terminal swallows Ctrl+V, so
image paste needs its own key. The chrome-devtools plugin starts its server through npx (~190 MB extra per session), so
its cached `plugin.json` is edited to run the mise-installed binary; a plugin update reverts that edit.

```jsonc
// ~/.claude/settings.json
"env": { "AGENT_BROWSER_IDLE_TIMEOUT_MS": "1800000" }
// ~/.claude/keybindings.json, Chat context
"alt+v": "chat:imagePaste"
// ~/.claude/plugins/cache/claude-plugins-official/chrome-devtools-mcp/1.11.0/.claude-plugin/plugin.json
"command": "chrome-devtools-mcp", "args": ["--no-usage-statistics"]
```
