# Network

## Vyro VPN · manual

Why (inferred): Vyro's GitHub org (`Vyro-ai`) is reachable only from the company VPN, but routing the whole machine
through it would slow everything else, so only GitHub in the browser and git/gh for `Vyro-ai` repos go through it.

OpenVPN runs inside a network namespace called `vyro-vpn`. A SOCKS5 proxy (microsocks) on `10.200.0.2:1080` inside
that namespace is the only way in. While the VPN is off, `Vyro-ai` git/gh and the sites in the PAC file fail instead
of falling back to the normal connection. Skip the gh wrapper once with `command gh …`.

**Daily use**

```sh
sudo systemctl start vyro-vpn                              # on
sudo systemctl stop vyro-vpn                               # off
curl --socks5-hostname 10.200.0.2:1080 ifconfig.me         # shows the VPN's IP when up
journalctl -u vyro-vpn -u vyro-vpn-socks -n 50             # logs
```

Undo the steps below in reverse order, with the VPN off.

**1. microsocks + openvpn installed**

```sh
sudo apt install microsocks
# undo: sudo apt purge microsocks
```

**2. VPN profile in /etc/openvpn/client (holds private keys, keep it out of this repo)**

```sh
sudo cp <profile>.ovpn /etc/openvpn/client/vyro.ovpn
# undo: sudo rm /etc/openvpn/client/vyro.ovpn
```

**3. Namespace script: creates the netns + veth before OpenVPN, then moves tun0 in on `--up`**

```sh
sudo tee /usr/local/sbin/vyro-vpn-netns.sh >/dev/null <<'EOF'
#!/bin/sh -e
if [ -z "$script_type" ]; then
    ip netns add vyro-vpn
    ip -n vyro-vpn link set lo up
    ip link add veth-vyro type veth peer name veth0 netns vyro-vpn
    ip addr add 10.200.0.1/30 dev veth-vyro
    ip link set veth-vyro up
    ip -n vyro-vpn addr add 10.200.0.2/30 dev veth0
    ip -n vyro-vpn link set veth0 up
    exit
fi
ip link set "$dev" netns vyro-vpn
if [ -n "$ifconfig_netmask" ]; then
    ip -n vyro-vpn addr add "$ifconfig_local/$ifconfig_netmask" dev "$dev"
else
    ip -n vyro-vpn addr add "$ifconfig_local" peer "$ifconfig_remote" dev "$dev"
fi
ip -n vyro-vpn link set "$dev" up mtu "$tun_mtu"
ip -n vyro-vpn route replace default dev "$dev"
EOF
sudo chmod +x /usr/local/sbin/vyro-vpn-netns.sh
# undo: sudo rm /usr/local/sbin/vyro-vpn-netns.sh
```

**4. Two systemd services: OpenVPN in the netns (leaves host DNS and routes alone), microsocks bound to it with its
own DNS file. Nothing starts at boot**

microsocks looks hostnames up inside the netns, where the host's `127.0.0.53` stub doesn't exist, so it gets public
resolvers through `/etc/netns/vyro-vpn/resolv.conf`.

```sh
sudo mkdir -p /etc/netns/vyro-vpn
printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' | sudo tee /etc/netns/vyro-vpn/resolv.conf
```

```ini
# /etc/systemd/system/vyro-vpn.service
[Unit]
Description=Vyro OpenVPN inside netns "vyro-vpn"
After=network-online.target
Wants=network-online.target

[Service]
Type=notify
WorkingDirectory=/etc/openvpn/client
ExecStartPre=/usr/local/sbin/vyro-vpn-netns.sh
ExecStart=/usr/sbin/openvpn --config vyro.ovpn --disable-dco --dns-updown disable --ifconfig-noexec --route-noexec --script-security 2 --up /usr/local/sbin/vyro-vpn-netns.sh
ExecStopPost=/usr/sbin/ip netns del vyro-vpn
```

```ini
# /etc/systemd/system/vyro-vpn-socks.service
[Unit]
Description=SOCKS5 proxy into the Vyro VPN netns
BindsTo=vyro-vpn.service
After=vyro-vpn.service

[Service]
NetworkNamespacePath=/run/netns/vyro-vpn
BindReadOnlyPaths=/etc/netns/vyro-vpn/resolv.conf:/etc/resolv.conf
DynamicUser=yes
ExecStart=/usr/bin/microsocks -i 10.200.0.2 -p 1080

[Install]
WantedBy=vyro-vpn.service
```

```sh
sudo systemctl daemon-reload
sudo systemctl enable vyro-vpn-socks
# undo:
sudo systemctl disable vyro-vpn-socks
sudo rm /etc/systemd/system/vyro-vpn.service /etc/systemd/system/vyro-vpn-socks.service
sudo rm -r /etc/netns/vyro-vpn
sudo systemctl daemon-reload
ip netns list   # if "vyro-vpn" remains: sudo ip netns del vyro-vpn
```

**5. PAC file for Zen (must sit in Zen's own sandbox folder). A browser only sees the host, so all of GitHub goes
through the VPN here, not just `Vyro-ai`**

```js
// ~/.var/app/app.zen_browser.zen/vyro-vpn.pac
const VPN = ["github.com", "githubusercontent.com", "ifconfig.me"];
function FindProxyForURL(url, host) {
  return VPN.some(d => host === d || host.endsWith("." + d)) ? "SOCKS5 10.200.0.2:1080" : "DIRECT";
}
// undo (after step 6): rm ~/.var/app/app.zen_browser.zen/vyro-vpn.pac
```

**6. Zen proxy setting (Settings → Network Settings → Automatic proxy configuration URL; Reload after PAC edits)**

```js
// prefs.js
user_pref("network.proxy.type", 2);
user_pref("network.proxy.autoconfig_url", "file:///home/satop/.var/app/app.zen_browser.zen/vyro-vpn.pac");
// undo: set the dialog back to "Use system proxy settings", restart Zen
```

**7. git through the proxy only for `Vyro-ai` repos (linked from dotfiles). HTTPS remotes match by URL prefix; SSH remotes are
rewritten to the `github-vyro` host from step 8**

```ini
# .config/git/vyro-vpn.gitconfig
[http "https://github.com/Vyro-ai/"]
	proxy = socks5h://10.200.0.2:1080
[url "git@github-vyro:Vyro-ai/"]
	insteadOf = git@github.com:Vyro-ai/

# end of .gitconfig
[include]
	path = ~/.config/git/vyro-vpn.gitconfig
```

```sh
git config --get-urlmatch http.proxy https://github.com/Vyro-ai/x   # check: prints the proxy; other orgs print nothing
# undo: rm ~/dotfiles/.config/git/vyro-vpn.gitconfig ~/.config/git/vyro-vpn.gitconfig, delete the [include] lines and its [dotfiles] line in .config/mise/conf.d/dotfiles.toml
```

**8. SSH host alias through the proxy (`~/.ssh/config`, not in this repo)**

```
Host github-vyro
	HostName github.com
	HostKeyAlias github.com
	User git
	ProxyCommand nc -X 5 -x 10.200.0.2:1080 %h %p
# undo: delete the block (the file holds nothing else: rm ~/.ssh/config)
```

**9. gh wrapper: API calls through the proxy when the repo's origin is in `Vyro-ai` or an argument names the org**

```zsh
# end of zsh/60-functions.zsh
gh() { [[ $(git remote get-url origin 2>/dev/null) == *[:/]Vyro-ai/* || "$*" == *Vyro-ai* ]] && local -x HTTPS_PROXY=socks5h://10.200.0.2:1080; command gh "$@"; }
# undo: delete it and its comment line, exec zsh
```
