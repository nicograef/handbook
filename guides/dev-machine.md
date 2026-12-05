# New Dev Machine

Take a fresh Ubuntu laptop or a Debian dev server to a working toolchain with [scripts/setup-dev-machine.sh](../scripts/setup-dev-machine.sh).

## Prerequisites

Ubuntu or Debian with a `sudo` user. Cloning needs `git`; the script stops without `jq`:

```bash
sudo apt install -y git jq
```

Have your git name and email ready, and a browser logged in to GitHub.

The script refuses a server that setup-server.sh provisioned unless `/etc/handbook-role` says `dev`.
A dev or agent server declares it with one [setup-server.sh](../scripts/setup-server.sh) rerun with `HOST_ROLE=dev`, per [provision-server.md#rerun](provision-server.md#rerun).

## Set up

1. **Clone the handbook** — over HTTPS, since no key exists yet. The script switches `origin` to SSH later.
   `~/r/handbook` then holds the clone:

   ```bash
   mkdir -p ~/r && git clone https://github.com/nicograef/handbook.git ~/r/handbook
   ```

   The Claude config enables the `nico` plugin from `/home/nico/r/handbook/plugin`.
   Another clone path edits `extraKnownMarketplaces` in [claude/settings.json](../claude/settings.json).

2. **Run the script** — it prints one line per item, then asks `[Y/n/q]` before each fix.
   It ends with `Done – open a new terminal`; a skipped item ends it with `Still differs`:

   ```bash
   sudo ~/r/handbook/scripts/setup-dev-machine.sh
   ```

   These prompts need you, in this order:

   | Prompt | Answer |
   | --- | --- |
   | `git user.name:` / `git user.email:` | Your git identity |
   | `Enter passphrase` | A passphrase for `~/.ssh/id_ed25519`, or empty |
   | `gh auth login` | Log in with a web browser |
   | `gh auth refresh`, only for a login without the key read scopes | Approve them in the browser |
   | `Key title on GitHub` | This machine's name; Enter takes the hostname |
   | `gh auth refresh`, twice around a key upload | Approve the write scopes, then their removal |

3. **New login** — log out and back in. The session then has the `docker` group, and the terminal finds the Nerd Font.

## Update

Rerun the script to update the tools it installs. Unattended upgrades update the rest; Docker gets only their security fixes. `--yes` applies every fix without asking, except the prompts above and removing an apt neovim or nodejs:

```bash
sudo ~/r/handbook/scripts/setup-dev-machine.sh --yes
```

The script keeps the Neovim plugins at the lockfile; [Update plugins](neovim.md#update-plugins) moves the lockfile.

## Verify

`--check` needs no root and changes nothing:

```bash
~/r/handbook/scripts/setup-dev-machine.sh --check   # → every item row starts with ok, then "Everything matches the handbook"
docker run --rm hello-world | grep Hello             # → Hello from Docker!
```

## Troubleshooting

**`403 Forbidden` from golang.org or storage.googleapis.com on Go tools.** Google refuses some providers' IPv6 ranges, OVHcloud's among them. The snap's Go resolves on its own and ignores `/etc/gai.conf`, so pin both hosts to IPv4 and rerun the script:

```bash
printf '%s\tgolang.org\n%s\tstorage.googleapis.com\n' \
  "$(getent ahostsv4 golang.org | awk 'NR==1{print $1}')" \
  "$(getent ahostsv4 storage.googleapis.com | awk 'NR==1{print $1}')" | sudo tee -a /etc/hosts
```

A host whose `/etc/hosts` cloud-init manages (`manage_etc_hosts`) takes the pins in its cloud-init code instead.

