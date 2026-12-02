# Vyro VPN: only chosen apps and sites

The `.ovpn` profile runs inside its own network namespace called `vpn`, so the rest of the system stays on the normal
connection. Traffic gets into the tunnel in two ways, both through a SOCKS5 proxy (microsocks) on `10.200.0.2:1080`
that lives inside the namespace:

- **Sites in the browser:** a PAC file sends the listed domains to the proxy.
- **git in repos under `~/work`:** a git config scoped to that folder routes every git run there through the proxy:
  terminal, VS Code's Source Control panel, hooks, scripts and clones into `~/work`.
- **`gh` typed in zsh inside `~/work`:** a shell wrapper routes its API calls through the proxy.

Everywhere else git and gh go direct. No whole apps run through the VPN, and VS Code itself stays on the normal
connection.

When the VPN is off, the listed sites, git push/pull/fetch in `~/work` and `gh` there fail. They never fall back to the
normal connection. To skip the `gh` wrapper once, use `command gh …`.

## Daily use

| | Command |
|---|---|
| VPN on | `sudo systemctl start vpn-ns` |
| VPN off | `sudo systemctl stop vpn-ns` |
| Is it up? | `curl --socks5-hostname 10.200.0.2:1080 ifconfig.me` shows the VPN server's IP, not your own |
| Logs | `journalctl -u vpn-ns -u vpn-socks -n 50` |
| Change which sites use it | Edit the `VPN = [...]` line in the PAC file, then click **Reload** in the browser's Network Settings |

## What was set up, and how to undo each step

Undo in reverse order (step 9 first). Turn the VPN off before starting: `sudo systemctl stop vpn-ns`.

### 1. Installed microsocks (the SOCKS5 proxy)

```sh
sudo apt install microsocks
```

**Undo:** `sudo apt purge microsocks`. The daily sync drops it from `apt/packages.list` by itself.

OpenVPN (`openvpn` 2.7.0, Ubuntu security archive) was already installed and stays.

### 2. Copied the VPN profile

```sh
sudo mkdir -p /etc/openvpn/client
sudo cp <profile>.ovpn /etc/openvpn/client/vpn.ovpn
```

No login file was needed (`vpn.auth` does not exist). The profile holds private keys, so keep it out of this repo.

**Undo:** `sudo rm /etc/openvpn/client/vpn.ovpn`. The `/etc/openvpn/client` folder came with the openvpn package, so leave it.

### 3. Namespace script: `/usr/local/sbin/vpn-netns.sh`

Run twice per start:

- **By systemd, before OpenVPN:** creates namespace `vpn` and a veth pair, `veth-vpn` (host, `10.200.0.1`) ↔ `veth0`
  (namespace, `10.200.0.2`).
- **By OpenVPN, once connected (`--up`):** moves `tun0` into the namespace and makes it the namespace's only default route.

```sh
sudo tee /usr/local/sbin/vpn-netns.sh >/dev/null <<'EOF'
#!/bin/sh -e
if [ -z "$script_type" ]; then
    ip netns add vpn
    ip -n vpn link set lo up
    ip link add veth-vpn type veth peer name veth0 netns vpn
    ip addr add 10.200.0.1/30 dev veth-vpn
    ip link set veth-vpn up
    ip -n vpn addr add 10.200.0.2/30 dev veth0
    ip -n vpn link set veth0 up
    exit
fi
ip link set "$dev" netns vpn
if [ -n "$ifconfig_netmask" ]; then
    ip -n vpn addr add "$ifconfig_local/$ifconfig_netmask" dev "$dev"
else
    ip -n vpn addr add "$ifconfig_local" peer "$ifconfig_remote" dev "$dev"
fi
ip -n vpn link set "$dev" up mtu "$tun_mtu"
ip -n vpn route replace default dev "$dev"
EOF
sudo chmod +x /usr/local/sbin/vpn-netns.sh
```

**Undo:** `sudo rm /usr/local/sbin/vpn-netns.sh`

### 4. Two systemd services

- **`/etc/systemd/system/vpn-ns.service`** runs the script above, then OpenVPN. The flags stop OpenVPN from touching
  the host's DNS, addresses and routes. `Type=notify` makes `systemctl start` wait until the VPN is connected.
  Stopping it deletes the namespace.
- **`/etc/systemd/system/vpn-socks.service`** runs microsocks inside the namespace, as a throwaway user. It starts and
  stops together with `vpn-ns`.

```ini
# /etc/systemd/system/vpn-ns.service
[Unit]
Description=OpenVPN inside netns "vpn"
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
WorkingDirectory=/etc/openvpn/client
ExecStartPre=/usr/local/sbin/vpn-netns.sh
ExecStart=/usr/sbin/openvpn --config vpn.ovpn --disable-dco --dns-updown disable --ifconfig-noexec --route-noexec --script-security 2 --up /usr/local/sbin/vpn-netns.sh
ExecStopPost=/usr/sbin/ip netns del vpn
```

```ini
# /etc/systemd/system/vpn-socks.service
[Unit]
Description=SOCKS5 proxy into the VPN netns
BindsTo=vpn-ns.service
After=vpn-ns.service

[Service]
NetworkNamespacePath=/run/netns/vpn
DynamicUser=yes
ExecStart=/usr/bin/microsocks -i 10.200.0.2 -p 1080

[Install]
WantedBy=vpn-ns.service
```

Then:

```sh
sudo systemctl daemon-reload
sudo systemctl enable vpn-socks   # creates /etc/systemd/system/vpn-ns.service.wants/vpn-socks.service
```

Nothing starts at boot. `vpn-ns` only runs when started by hand.

**Undo:**

```sh
sudo systemctl stop vpn-ns
sudo systemctl disable vpn-socks
sudo rm /etc/systemd/system/vpn-ns.service /etc/systemd/system/vpn-socks.service
sudo systemctl daemon-reload
ip netns list   # should print nothing; if "vpn" is still there: sudo ip netns del vpn
```

### 5. PAC file for Zen (the browser in use)

`~/.var/app/app.zen_browser.zen/vpn.pac`. It has to sit in Zen's own folder, because the Flatpak sandbox can't read
any other app's folder.

```js
const VPN = ["github.com", "githubusercontent.com", "ifconfig.me"];
function FindProxyForURL(url, host) {
  return VPN.some(d => host === d || host.endsWith("." + d)) ? "SOCKS5 10.200.0.2:1080" : "DIRECT";
}
```

**Undo:** `rm ~/.var/app/app.zen_browser.zen/vpn.pac` (after step 6's undo).

### 6. Zen proxy setting

In Zen: **Settings → Network Settings → Settings… → Automatic proxy configuration URL** set to
`file:///home/satop/.var/app/app.zen_browser.zen/vpn.pac`. This is stored in the profile's `prefs.js` as
`network.proxy.type = 2` and `network.proxy.autoconfig_url`.

**Undo:** set the same dialog back to **Use system proxy settings**, then quit and reopen Zen.

### 7. PAC file for Firefox (unused)

`~/.var/app/org.mozilla.firefox/vpn.pac` was created first, but Firefox's proxy setting was never changed, so nothing
uses this file. To use VPN sites in Firefox, do step 6 in Firefox with this file's `file://` URL.

**Undo:** `rm ~/.var/app/org.mozilla.firefox/vpn.pac`

### 8. git config scoped to `~/work`

New file `.config/git/vyro-vpn.gitconfig` in this repo, stowed to `~/.config/git/vyro-vpn.gitconfig`:

```ini
[core]
	sshCommand = ssh -o ProxyCommand='nc -X 5 -x 10.200.0.2:1080 %h %p'
[http]
	proxy = socks5h://10.200.0.2:1080
```

Included only for repos under `~/work`, from the end of `.gitconfig`:

```ini
[includeIf "gitdir:~/work/"]
	path = ~/.config/git/vyro-vpn.gitconfig
```

Then linked with `stow -d ~/dotfiles -t ~ .`.

- **What it covers:** `sshCommand` sends SSH remotes (`git@github.com:Vyro-ai/…`) through the proxy via `nc`, and
  `http.proxy` covers HTTPS remotes. Any program running git in those repos is covered, including clones into `~/work`.
- **Check:** in a work repo, `git config core.sshCommand` prints the line above. In any other repo it prints nothing.

**Undo:**

```sh
rm ~/.config/git/vyro-vpn.gitconfig ~/dotfiles/.config/git/vyro-vpn.gitconfig
rmdir ~/dotfiles/.config/git
```

Then delete the two `includeIf` lines from `~/dotfiles/.gitconfig`.

### 9. `gh` wrapper for `~/work`

gh makes its own API requests and ignores git's config, so it needs a wrapper. It is at the end of
`zsh/60-functions.zsh`:

```zsh
#* gh's API calls go through the Vyro VPN inside ~/work; git is covered by .config/git/vyro-vpn.gitconfig (vyro-vpn.md)
gh() { [[ $PWD/ == $HOME/work/* ]] && local -x HTTPS_PROXY=socks5h://10.200.0.2:1080; command gh "$@"; }
```

It only applies to that one `gh` command, and only when the current folder is `~/work` or inside it. VS Code's GitHub
Pull Requests extension doesn't use it, so it stays on the normal connection.

**Undo:** delete those two lines, then `exec zsh`.

### 10. This note

`vyro-vpn.md` is listed in `.stow-local-ignore` so stow doesn't link it into `$HOME`.

**Undo:** `rm vyro-vpn.md` and remove its `.stow-local-ignore` line.

## Not changed

- Unattended upgrades are still off (they were turned off on 2026-07-03, unrelated to this setup). openvpn and
  microsocks update only through `apt upgrade` / Software Updater. To turn automatic security updates back on:
  `sudo dpkg-reconfigure -plow unattended-upgrades`.
- The system DNS, routes and NetworkManager were not touched. Nothing was imported into GNOME's VPN settings.
