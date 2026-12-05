# Apps

**wl-copy shim: OSC 52 in Ghostty, VS Code and tmux terminals** · bootstrap `initApt.sh`

Why: GNOME has no data-control protocol, so the real wl-copy grabs focus to set the clipboard, and the window blinks
on every copy from Claude Code, turbo or nvim. Claude Code starts it detached (no controlling tty), so the shim
writes to the parent's pts; tmux only when `set-clipboard on` (Aggregor's tmux.conf).

```sh
sudo install -m 755 ~/dotfiles/usr-local-bin/wl-copy /usr/local/bin/wl-copy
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
