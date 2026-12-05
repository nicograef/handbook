# Provision a New Debian / Ubuntu VPS

Provision and harden a fresh VPS with [`scripts/setup-server.sh`](../scripts/setup-server.sh).
github.com has no IPv6 address, so an IPv6-only server runs [Set DNS64 resolvers](ipv6-only-vps.md#set-dns64-resolvers) before [Link the handbook dotfiles](#link-the-handbook-dotfiles).
It runs the rest of [ipv6-only-vps.md](ipv6-only-vps.md) after [Verify](#verify).

## Prerequisites

Collect a value for every variable in the Configuration block at the top of
[`scripts/setup-server.sh`](../scripts/setup-server.sh) before running. The steps
also use placeholders not in that block:

- A handbook clone on your laptop
- `<host>` — server IP or hostname (SSH target)
- `<username>` — the `USERNAME` the script creates
- `<name>` and `<fqdn>` — the host's short name and domain, such as `staging` and `staging.example.com`
- netcup path only: `<server>` — the server's id or name in the SCP, for [`scripts/netcup.sh`](../scripts/netcup.sh)

## Provision over SSH

The script runs as root over SSH.

1. **Make root reachable by your SSH key.** On netcup, for example, pick your key in the image dialog.
   Leave **Create additional user** off there, so the key goes to root.

   Expected: `ssh root@<host> true` succeeds without a password prompt.

2. **Copy the scripts to the server and run the copy as root.** The invocation is in the header comment of
   [`scripts/setup-server.sh`](../scripts/setup-server.sh). The script creates `<username>` and disables root login.
   It installs the copied `report-health.sh` beside it.

   Expected: the run prints the `Setup complete` summary.

3. **Close the netcup firewall from your laptop**, in a handbook clone ([why](../reference/netcup.md#firewall-model)). A host serving nothing applies `netcup-firewall-ssh.json` and attaches `ssh-only`:

   ```bash
   scripts/netcup.sh login
   scripts/netcup.sh policy-apply templates/netcup-firewall-web.json
   scripts/netcup.sh firewall-attach <server> web-server
   ```

   Expected: the firewall JSON lists `web-server` under `userPolicies`, with `"ingressImplicitRule": "DROP_ALL"`.

## Name the host

netcup images ship a generated name such as `v2202510308862394466`, which the prompt and the health pings show.

1. **Set the `/etc/hosts` lines first, then the name**, so sudo still resolves the host:

   ```bash
   ssh <username>@<host>
   old=$(hostname)
   sudo sed -i "s/$old\.\S* $old\$/<fqdn> <name>/" /etc/hosts
   sudo hostnamectl set-hostname <name>
   echo <fqdn> | sudo tee /etc/mailname
   ```

   Expected: `hostname` prints `<name>`, and a new login shows it in the prompt.

## Install tmux and the CLI tools

Without bat, eza, fd-find or fzf, their aliases in
[dotfiles/.bash_aliases](../dotfiles/.bash_aliases) stay inactive.

1. **Log in as `<username>` and install them:**

   ```bash
   ssh <username>@<host>
   sudo apt install -y tmux bat eza fzf fd-find ripgrep git-delta
   ```

   Expected: apt ends without errors.

## Link the handbook dotfiles

A read-only https clone supplies the aliases, prompt and tmux config; the [install-dotfiles.sh](../scripts/install-dotfiles.sh) header lists the rest.
Project repos clone with the read-only deploy keys of [deploy.md](deploy.md#first-deploy).

1. **Clone the handbook and run install.sh:**

   ```bash
   mkdir -p ~/r && git clone https://github.com/nicograef/handbook.git ~/r/handbook
   ~/r/handbook/install.sh
   ```

   Expected: it ends with `Done – restart your shell`. A later `git -C ~/r/handbook pull` updates every linked file.

## Rerun

The script reruns on a set-up host as step 1 of the [maintenance checklist](maintenance.md#four-weekly-checklist).

A host that cloud-init or other infrastructure code built takes neither this script nor `host-audit.sh`; its changes go through that code.
Its dev toolchain still takes [setup-dev-machine.sh](dev-machine.md) once its `/etc/handbook-role` says `dev`.

## Verify

[`scripts/host-audit.sh`](../scripts/host-audit.sh) reads every setting `setup-server.sh` applies, and changes nothing.
It expects the Configuration recorded in `/etc/handbook-host.env`, and FAILs without that file.
Keep the output: each [maintenance pass](maintenance.md#verify) compares against it.

```bash
ssh <username>@<host>
git -C ~/r/handbook pull --ff-only && sudo ~/r/handbook/scripts/host-audit.sh | tee "audit-$(hostname)-$(date +%F).txt"
readlink ~/.bash_aliases
docker run --rm hello-world
exit
# from the laptop
ssh root@<host> true
# netcup only, from a handbook clone
scripts/netcup.sh firewall-get <server>
```

| Check | Expected |
| --- | --- |
| `host-audit.sh` | Ends with `no FAIL`; read every `note` and raw list once |
| `readlink` | `<home>/r/handbook/dotfiles/.bash_aliases` |
| `hello-world` | Prints the Docker confirmation message; a host with `INSTALL_DOCKER=false` skips it |
| `ssh root@<host>` | `Permission denied (publickey)` |
| netcup `firewall-get` | The netcup default policies, then the user policy; `"consistent": true` |
