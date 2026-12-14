#!/usr/bin/env bash
#* Bootstrap a fresh Ubuntu PC with mise: ssh keys -> GitHub -> mise -> `mise bootstrap` from this repo.
#* Everything after mise itself is declared in .config/mise/conf.d/ (one file per area, packages.toml generated).
set -euo pipefail

#* 1. ssh keys: auth + commit signing. The file names are fixed (.gitconfig's signingkey path names the signing one);
#*    a new key's comment ends in its GitHub title, <user>-<host>-<auth|signing>-key-<id>, so titles never clash.
auth=~/.ssh/id_ed25519 sign=~/.ssh/gitCommitSigningKey
mkdir -p ~/.ssh && chmod 700 ~/.ssh
if [[ ! -f $auth || ! -f $sign ]]; then
	echo "SSH keys:"
	echo "  [n] new keys for this PC"
	echo "  [f] copy from a folder (USB stick, backup)"
	echo "  [c] copy from another PC over SSH"
	read -rp "Choice [n]: " how < /dev/tty
	#* both copies take the whole ~/.ssh (other keys, config, known_hosts) and never overwrite a file already here.
	#* tar, not cp: uutils cp -Rn skips subfolders
	case $how in
	f | F)
		read -rp "Folder with the old ~/.ssh files: " dir < /dev/tty
		tar -C "${dir/#\~/$HOME}" -cf - . | tar -C ~/.ssh --skip-old-files -xf - \
			|| echo "Copy failed; new keys are made for whatever is missing."
		;;
	c | C)
		echo "The other PC needs an SSH server: sudo apt install openssh-server (remove it afterwards if unused)."
		read -rp "Other PC as user@host (host: its hostname, or <hostname>.local on the same network): " src < /dev/tty
		ssh -n -o StrictHostKeyChecking=accept-new "$src" 'tar -C ~/.ssh -cf - .' | tar -C ~/.ssh --skip-old-files -xf - \
			|| echo "Copy failed; new keys are made for whatever is missing."
		;;
	esac
	chmod -R go= ~/.ssh # USB filesystems hand out 644/755, and ssh refuses a private key others can read
fi

new=()
if [[ ! -f $auth || ! -f $sign ]]; then
	email=""
	until [[ $email == ?*@?* ]]; do
		read -rp "Email for the SSH keys: " email < /dev/tty
	done
	nid=$(head -c 6 /dev/urandom | base64 | tr '+/' '-_') # 8 url-safe chars, nanoid's alphabet
	name=$(id -un)-$(uname -n)
	[[ -f $auth ]] || { ssh-keygen -q -t ed25519 -C "$email $name-auth-key-$nid" -f "$auth" -N "" && new+=("$auth.pub:Authentication Key"); }
	[[ -f $sign ]] || { ssh-keygen -q -t ed25519 -C "$email $name-signing-key-$nid" -f "$sign" -N "" && new+=("$sign.pub:Signing Key"); }
fi
if ((${#new[@]})); then
	echo
	echo "Add each key at https://github.com/settings/keys -> New SSH key, with this title and key type:"
	for k in "${new[@]}"; do
		echo
		echo "Title:    $(awk '{print $NF}' "${k%%:*}")"
		echo "Key type: ${k#*:}"
		cat "${k%%:*}"
	done
	echo
fi

#* 2. wait until github accepts the auth key (-n: ssh must not read this script's stdin)
until [[ "$(ssh -n -o StrictHostKeyChecking=accept-new -T git@github.com 2>&1 || true)" == *"successfully authenticated"* ]]; do
	read -rp "GitHub hasn't accepted the key yet — add it, then press Enter to retry... " < /dev/tty
done
echo "GitHub auth OK."

#* 3. mise from its apt repo via extrepo; apt.toml then swaps extrepo's source file for its own declared one
sudo apt update && sudo apt install -y extrepo git
sudo extrepo enable mise
sudo apt update && sudo apt install -y mise

#* 4. clone to ~/dotfiles, link ~/.config/mise to its .config/mise, apply everything declared there
#* --yes: config.toml's `yes = true` isn't on this machine until the clone
mise bootstrap --yes --from git@github.com:m-salman-afzal/dotfiles.git --from-dir ~/dotfiles --config-dir .config/mise

#* 5. flatpak arrived in step 4's apt pass, after mise had skipped the flatpak entries for lack of it
mise bootstrap --yes --only packages

echo "Done. Log out/in to land in zsh and load the GNOME extensions; reboot for the inotify limits and kdump RAM."
