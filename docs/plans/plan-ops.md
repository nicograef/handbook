# Plan: Server operations

> Source PRD: n/a

## Goal

Make deploy, provisioning and the server runbooks correct, single-sourced and smaller.
Every migration runs inside the deploy, and the roll back and the rerun contract tell the truth.
Duplicated rules (log rotation, the 80 % threshold, the TLS heartbeat, unused netcup sections) leave.

- Landing: step 2, the last writer lane to land, after orchestration and harness; it waits for rules (step 1).
- Scaffolding phase B (step 4) waits for this plan: SC-C11 builds `Dockerfile.migrate`, SC-C13 reads the prod templates.
- Gate per phase: `make check test`. Phases run in order in one writer lane.

## Architectural decisions

- X53: rules deletes the guide 150-line cap first. OP-C20 drops its 3-line trim.
- X57: OP-C1 adds the `migrate` entry to `templates/release.yml`; scaffolding's SC-C11 builds it later.
- Shared `scripts/check-repo.sh`: ops edits only the report-health digest contract (OP-C2, F1 b), `server_audit_contract` (OP-C14, OP-F5) and a new appended contract (OP-C28). A deleted contract renumbers the rest in the same commit.
- Shared `README.md`: only rows of files this plan adds, deletes or makes false; one row per line, no re-padding.
- Shared `guides/new-project.md` (scaffolding): only OP-C1's copy-step clause and its Expected.

## Inventory

- `templates/{docker-compose.prod.yml,release.yml,prod-init.sh,backup-postgres.sh,Caddyfile}` — deploy path, phases 1-3, 10, 13.
- `templates/Dockerfile.migrate` (new) — the release-tagged migrate image, phase 1.
- `templates/netcup-firewall-{web,ssh}.json` — fail2ban description (phase 14), DNS sources (phase 13 contract).
- `scripts/setup-server.sh` — provisioning; touched in phases 3, 4, 6, 7, 8, 13, 14.
- `scripts/host-audit.sh` — audit; touched in phases 4, 5, 6, 8, 9, 13, 14.
- `scripts/report-health.sh — check_reboot()`, `scripts/test-report-health.sh` — phase 7.
- `scripts/netcup.sh — cmd_snapshot_create()` — phase 13.
- `scripts/lib/host-config.sh` (new, OP-F1 b only) — phase 6.
- `scripts/check-repo.sh — check_contracts()`, `server_audit_contract()` — shared, rules-owned.
- `guides/{provision-server,ipv6-only-vps,deploy,backup-restore,postgres-upgrade,monitoring,host-history,host-report,maintenance}.md`.
- `reference/{postgresql,linux-services,netcup}.md`.
- Lands from rules: G-C26 (EXIT-trap verdict) and RG-C19 (header shrink) in `scripts/test-report-health.sh`; RG-C19's lib-header rule applies to the new `scripts/lib/host-config.sh`.

## Open questions / Risks

Owner forks; each must be answered before the run starts.
The rulings are folded in first: losing variants, a void phase and the losing half of each criterion are deleted.
implement-plan ticks only `- [ ]` lines, so no either/or criterion may reach the run.

| id | question | options and consequences | recommendation | gates |
| --- | --- | --- | --- | --- |
| OP-F1 | Keep piped `ssh … bash -s < script`, or `scp -r scripts` first? | (a) `main()` wrap plus noninteractive apt; fetch, `HANDBOOK_REF`, digest and the digest contract stay; OP-C14 cannot land; OP-C8 bumps the digest. (b) scp then run the copy (about −42 lines); fetch, ref, digest, step 1d and the digest contract go; a public `handbook-scripts` dir stays in root's home. | (b) | Phase 4 variant, phase 6 (b only), phase 7 digest line |
| OP-F2 | How does a fixed report-health reach older hosts? | (a) host-audit FAILs when the installed copy differs from the clone's (+7); upgrades stay interactive. (b) maintenance step 1 reruns `setup-server.sh` (−4); the upgrade runs `-y`, its list goes unread, ssh and Docker restart in the window. | (b) | Phase 5 variant |
| OP-F3 | Provisioning installs the sysstat record, deleting `guides/host-history.md`? | (a) setup step plus audit checks (about −83), after one read of Ubuntu 26.04's sysstat defaults; two troubleshooting notes go. (c) the guide stays a manual prerequisite (+2). | (a), gated on the read | Phase 8 variant, phase 13 host-history placeholder |
| OP-F4 | Run a second host that pulls dumps off production? | (a) rrsync-restricted pull, own heartbeat, about 15 guide lines; costs a second server on the same netcup account. (b) no; the gap stays stated. | (a) | Phase 11 off-host section |
| OP-F5 (OP-C25) | Remove fail2ban where sshd applies per-source penalties? | (a) keep; phase 14 is void. (b) remove after one `sudo sshd -T \| grep -i persourcepenalties` read (−30 to −50 lines); a host without the option loses its only ban. | (b), gated on the read | Phase 14 |

Risks and probes:

- Phase 1 probe: `docker compose up -d --wait` with an exited one-shot dependency is unverified upstream. 2 of 2 template-derived projects use it.
- Phase 3 probe: Compose `deploy.resources.limits` enforcement is undocumented; one `docker inspect` read decides.
- Phase 7 probe: `stat -c %W /run/reboot-required` on Debian 13 needs a Debian 13 host; the owner or a Debian 13 VM reads it.
- Phases 1 and 7 carry no fallback. A failed probe stops the phase, and the owner hears the result.
- Phase 10: OP-C17's `tls` drop-in sits beside the `disk` drop-in, since OP-C13 keeps `disk` with its literal `80`.
- `scripts/check-repo.sh` contract numbers shift in phase 4 under F1 (b); land it after rebasing on orchestration and harness.

## Phase 1: Migrations run inside the deploy

**Depends on**: none

### Context

- OP-C1. Evidence: no deploy step applies a migration; `grep -i migrat templates/prod-init.sh` finds 3 comments only.
- `templates/prod-init.sh` — "From here on the new release may migrate the schema"; dump precedes `up -d --wait`, a failed `up` prints `rollback_hint`.
- `reference/postgresql.md` — "Run migrations" wrapper expands host-shell `DB_URL` variables nothing sets.
- `templates/ci.yml` — `MIGRATE_VERSION: v4.20.1`.
- `templates/release.yml` — matrix `include` lists `backend` and `edge`.
- `guides/new-project.md` — "Copy the production files" step 1 and its Expected list `postgres`, `backend` and `reverse-proxy`.

### What to build

- `templates/Dockerfile.migrate` (new), copied as `database/Dockerfile`: `FROM migrate/migrate:v4.20.1`, then `COPY migrations /migrations`. The tag equals ci.yml's `MIGRATE_VERSION`.
- `templates/release.yml`: matrix entry `service: migrate`, `context: ./database`, `file: ./database/Dockerfile`.
- `templates/docker-compose.prod.yml`: a one-shot `migrate` service:
  - image `ghcr.io/<owner>/<project>-migrate:v0.1.0`, `restart: "no"`, network `db-network`;
  - `depends_on: postgres: condition: service_healthy`;
  - `entrypoint` `migrate -path /migrations -database postgres://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}?sslmode=disable`, `command: ["up"]`;
  - a small `deploy.resources.limits` block, as the template's "Every service gets a memory and CPU limit" comment requires.
- `backend` gains `depends_on: migrate: condition: service_completed_successfully`.
- `templates/prod-init.sh`: unchanged.
- `reference/postgresql.md`:
  - "Run migrations" (wrapper, `DB_URL`, "Published-port form") goes.
  - The `Install golang-migrate` sentences move under "Create a migration".
  - "Recover a dirty database" runs `docker compose run --rm migrate version` and `docker compose run --rm migrate force <last-good-version>`.
- `guides/deploy.md`: First deploy step 7 and Update each gain one sentence: "The `migrate` service applies pending migrations before `backend` starts."
- `guides/new-project.md` copy step: a line `cp "$HANDBOOK/templates/Dockerfile.migrate" database/Dockerfile`; the Expected lists `postgres`, `migrate`, `backend` and `reverse-proxy`.
- `README.md`: one Templates row, "`templates/Dockerfile.migrate` — release-tagged golang-migrate image with the project's migrations; copied as `database/Dockerfile`".

### Acceptance criteria

- [ ] Probe: a scratch Compose file with a `busybox true` one-shot and a dependent service awaiting `service_completed_successfully` passes `docker compose up -d --wait` with exit 0. On failure, the phase stops and the owner hears the result.
- [ ] `docker compose -f templates/docker-compose.prod.yml --env-file templates/.env.example config --quiet && grep -n 'service_completed_successfully' templates/docker-compose.prod.yml` prints the backend line.
- [ ] `grep -h 'migrate/migrate:\|MIGRATE_VERSION:' templates/Dockerfile.migrate templates/ci.yml` shows one version twice.
- [ ] `grep -n 'DB_URL\|Published-port' reference/postgresql.md` prints nothing.
- [ ] `make check` passes (readme stage sees the new row, compose stage the new service).

## Phase 2: One roll-back path and one release tag

**Depends on**: 1

### Context

- OP-C3, OP-C4, OP-C9. Evidence: the rollback lives in 3 disagreeing copies; the hint tells the operator to edit a tracked file.
- `templates/prod-init.sh — rollback_hint()` — four `warn` lines, step 1 edits `$PROD_FILE`.
- `templates/prod-init.sh` — `pull || error "Pull failed. Nothing was changed."`.
- `guides/deploy.md` — "## Roll back": "The same steps undo a healthy update."; step 2 restores before any pull.
- `templates/docker-compose.prod.yml` — `image: ghcr.io/<owner>/<project>-edge:v0.1.0 # same tag as backend`.

### What to build

- OP-C3: `rollback_hint` prints one line: `Roll back to $DEPLOYED_TAG with $PRE_UPDATE_DUMP: follow guides/deploy.md#roll-back.`
- OP-C3: the pull error reads `Pull failed. This run changed nothing.`
- OP-C3: deploy.md Roll back order: revert and push; on the server `git pull --ff-only && docker compose pull`, before the restore stops the backend; restore; `ROLLBACK=1` deploy.
- OP-C4: deploy.md's second sentence becomes "To undo a healthy update, restore the newest dump taken before it; rows written since are lost."
- OP-C9: before the pull, prod-init fails when an image sharing the backend image's path up to its last hyphen carries a tag other than `TARGET_TAG`. The error reads `Image of <service> is not tagged $TARGET_TAG.`
- OP-C9: the `# same tag as backend` comment goes; deploy.md's Update diff shows every app image line (backend, edge, migrate).

### Acceptance criteria

- [ ] `grep -c 'warn' <(sed -n '/^rollback_hint/,/^}/p' templates/prod-init.sh)` prints 1.
- [ ] `grep -n 'This run changed nothing' templates/prod-init.sh` prints the pull line.
- [ ] `grep -n 'undo a healthy update' guides/deploy.md` shows the new sentence.
- [ ] `grep -n 'same tag as backend' templates/docker-compose.prod.yml` prints nothing, and `grep -n 'is not tagged' templates/prod-init.sh` shows the mixed-tag check above the pull.
- [ ] `make check` passes (lint stage shellchecks `templates/*.sh`).

## Phase 3: One log rotation and the memory-limit probe

**Depends on**: 2

### Context

- OP-C15, OP-C30. Evidence: rotation is set twice with two sizes (host 10m x 3, template 5m x 3); the merge hint prints on every rerun.
- `scripts/setup-server.sh` — step 6b, "/etc/docker/daemon.json already exists — merge these log-rotation keys manually:".
- `templates/docker-compose.prod.yml` — `x-logging: &default-logging`, its "Cap container logs" comment, three `logging: *default-logging` lines.

### What to build

- OP-C15: step 6b compares the existing `/etc/docker/daemon.json` with the expected keys through `jq`. It prints the merge hint only on a difference.
- OP-C15: the Compose template drops the anchor, its comment and the three `logging:` lines. The daemon's 10m x 3 is the only rotation setting.
- OP-C30: one probe; no guide line. On 0, the template's `deploy.resources.limits` blocks become `mem_limit` and `cpus` keys.

### Acceptance criteria

- [ ] Probe: on a scratch stack with `deploy.resources.limits`, `docker inspect --format '{{.Name}} {{.HostConfig.Memory}}' $(docker compose ps -q)` prints a non-zero Memory. On 0, the template carries `mem_limit` and `cpus` instead.
- [ ] `grep -c 'default-logging' templates/docker-compose.prod.yml` prints 0.
- [ ] `grep -n 'jq.*daemon.json' scripts/setup-server.sh` shows the comparison in step 6b.
- [ ] `make check` passes (compose and contracts stages: `server_audit_contract` still reads the daemon.json heredocs).

## Phase 4: The first provisioning run survives a stdin-reading child

**Depends on**: 3; OP-F1 answered

### Context

- OP-C2, OP-C7, OP-C26. Evidence: a piped repro prints only `one`, rc 0; no `DEBIAN_FRONTEND` anywhere in the script.
- `scripts/setup-server.sh` — header usage `bash -s" < scripts/setup-server.sh`, `run apt full-upgrade -y`, `HANDBOOK_REF`, `REPORT_HEALTH_SHA256`, `LOCAL_REPORT_HEALTH`, step 1d, `usage()`.
- `scripts/setup-server.sh — read_host_config()` and `scripts/host-audit.sh — read_host_config()` — both end "fix or delete the file".
- `scripts/host-audit.sh` — FAIL lines "ufw rules" (`not in EXTRA_UFW_PORTS`) and "docker" (`expected absent or inactive (INSTALL_DOCKER=false), read active`).
- `scripts/setup-server.sh` — `fallocate -l … || dd …` in step 1b.
- `scripts/check-repo.sh — check_contracts()` report-health digest contract; `guides/provision-server.md` step 2 and Prerequisites.

### What to build

- OP-C2, both options: export `DEBIAN_FRONTEND=noninteractive`. Every apt call carries `-o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold` and `</dev/null`, through one helper.
- OP-C2 under F1 (a): everything below the `read_host_config` block moves into `main() { …; }`; `main "$@"` is the last line. `declare -A HOST_CONFIG_PATTERN` stays outside.
- OP-C2 under F1 (b):
  - header usage: `scp -r scripts root@host:handbook-scripts`, then `ssh root@host "SSH_PUBLIC_KEY=... USER_PASSWORD_HASH=... bash handbook-scripts/setup-server.sh"` (plus the `--dry-run` line);
  - the script always installs its sibling `report-health.sh` and aborts before any change when it is missing;
  - `HANDBOOK_REF`, `LOCAL_REPORT_HEALTH`, `REPORT_HEALTH_SHA256`, the curl fetch, the sha256 check, step 1d and its header line go;
  - check-repo's digest contract goes; later contracts renumber; the `server_audit_contract` comment drops "fetched standalone";
  - provision-server.md drops "at a commit pushed to GitHub" and the sha256 sentence; step 2 says copy and run.
- OP-C7: both parse errors end at "fix that line".
- OP-C7: one header sentence: "Narrowing EXTRA_UFW_PORTS or setting INSTALL_DOCKER=false on a set-up host is manual; the audit's FAIL line names the command."
- OP-C7: host-audit's ufw FAIL line names `sudo ufw delete allow <port>`; its docker FAIL line names `sudo systemctl disable --now docker.socket docker containerd`.
- OP-C7: `usage()` and the rerun block show the `sudo INSTALL_DOCKER=true scripts/setup-server.sh` form; no `VAR=x sudo …` prefix form remains.
- OP-C26: the swapfile is created by the `dd` call alone; the comment says only why `fallocate` is not used.

### Acceptance criteria

- [ ] `grep -c 'DEBIAN_FRONTEND=noninteractive' scripts/setup-server.sh` prints at least 1, and `grep -nE '^\s*run apt ' scripts/setup-server.sh` prints nothing.
- [ ] F1 (a): `tail -n1 scripts/setup-server.sh` prints `main "$@"`. F1 (b): `grep -n 'bash -s\|HANDBOOK_REF\|REPORT_HEALTH_SHA256' scripts/setup-server.sh guides/provision-server.md scripts/check-repo.sh` prints nothing.
- [ ] `SSH_PUBLIC_KEY="$(cat ~/.ssh/id_ed25519.pub)" PASSWORDLESS_SUDO=true HOST_CONFIG_FILE=/nonexistent bash scripts/setup-server.sh --dry-run` exits 0.
- [ ] `grep -n 'or delete the file' scripts/setup-server.sh scripts/host-audit.sh` prints nothing, and `grep -n 'sudo INSTALL_DOCKER=true scripts/setup-server.sh' scripts/setup-server.sh` prints a line.
- [ ] `grep -n 'ufw delete\|disable --now' scripts/host-audit.sh` shows both FAIL lines.
- [ ] `grep -c fallocate scripts/setup-server.sh` prints at most 1.
- [ ] `make check` passes (contracts stage).

## Phase 5: Host scripts run from the server's clone

**Depends on**: 4; OP-F2 answered

### Context

- OP-C6. Evidence: one host gets handbook scripts by 3 routes; the audit is an unpinned curl of `main` run with sudo.
- `guides/provision-server.md` Verify, `guides/maintenance.md` Verify, `scripts/host-audit.sh` header — each `curl -fsSL https://raw.githubusercontent.com/nicograef/handbook/main/scripts/host-audit.sh -o host-audit.sh`.
- `guides/maintenance.md` step 1 `sudo apt update && sudo apt full-upgrade`; `guides/provision-server.md` "## Rerun".

### What to build

- All three places run `git -C ~/r/handbook pull --ff-only && sudo ~/r/handbook/scripts/host-audit.sh | tee "audit-$(hostname)-$(date +%F).txt"`.
- Under F2 (a): host-audit FAILs when `/usr/local/bin/report-health` differs from its sibling `report-health.sh`. The line names `sudo install -m 0755 ~/r/handbook/scripts/report-health.sh /usr/local/bin/report-health`.
- Under F2 (b):
  - maintenance.md step 1 becomes `git -C ~/r/handbook pull --ff-only && sudo ~/r/handbook/scripts/setup-server.sh`, with its Expected rewritten;
  - provision-server.md's Rerun section shrinks to one sentence linking the checklist;
  - maintenance.md's `host-audit.sh` Verify row reads "rerun step 1".

### Acceptance criteria

- [ ] `grep -rn 'raw.githubusercontent.com/nicograef/handbook' guides scripts/host-audit.sh` prints nothing (setup-server.sh is covered by Phase 4 under F1 b).
- [ ] F2 (a): `grep -n 'install -m 0755' scripts/host-audit.sh` prints the FAIL line. F2 (b): `grep -n 'setup-server.sh' guides/maintenance.md` shows step 1.
- [ ] `make check` passes (links and contracts stages).

## Phase 6: One host-config library

**Depends on**: 5; OP-F1 (b) only. Under F1 (a) this phase is void.

### Context

- OP-C14. Evidence: two byte-equal parser copies, kept equal by a perl and awk scrape of about 100 lines.
- Runs after phase 5: a lone curled `host-audit.sh` would lack its sibling library.
- `scripts/setup-server.sh` and `scripts/host-audit.sh` — `declare -A HOST_CONFIG_PATTERN`, `read_host_config()`, the shared `VAR="${VAR:-default}"` Configuration lines, the "holds an identical copy … check-repo compares them" comments.
- `scripts/check-repo.sh — server_audit_contract()` — header comment "both are fetched standalone, so they cannot source one shared file"; the defaults compare; "Both read the recorded configuration with the same copied parser".

### What to build

- `scripts/lib/host-config.sh` (new): `HOST_CONFIG_PATTERN`, `read_host_config`, the shared Configuration defaults.
- `README.md`: one row for `scripts/lib/host-config.sh` beside `scripts/lib/test-harness.sh`, naming both host scripts as its sourcers.
- Both host scripts source it from their own directory; the copies and both "identical copy" comments go.
- check-repo: the defaults compare and the parser byte-compare leave `server_audit_contract`. Parts for sshd pairs, log rotation, cron line and lingering stay.
- check-repo: the `server_audit_contract` header comment says only what it keeps equal; the standalone claim goes.

### Acceptance criteria

- [ ] `grep -c 'declare -A HOST_CONFIG_PATTERN' scripts/setup-server.sh scripts/host-audit.sh scripts/lib/host-config.sh` prints 0, 0, 1.
- [ ] `grep -n 'same copied parser\|standalone\|identical copy' scripts/check-repo.sh scripts/setup-server.sh scripts/host-audit.sh` prints nothing.
- [ ] The phase 4 dry-run command exits 0, and `make check` passes (readme stage sees the new row).

## Phase 7: A pending reboot is dated by the marker's birth

**Depends on**: 6 (5 under F1 a)

### Context

- OP-C8. Evidence: each reboot-requiring update resets the mtime, so a host updated every 13 days never exceeds the 14-day grace.
- `scripts/report-health.sh — check_reboot()` — `stat -c %Y "$REBOOT_REQUIRED_FILE"` and the comment "The marker's mtime dates it".
- `scripts/test-report-health.sh` — reboot fixtures under `$FIX/reboot-required`.
- `scripts/setup-server.sh` — `REPORT_HEALTH_SHA256`, only under F1 (a).

### What to build

- `check_reboot` counts days from the older of `stat -c %W` and the mtime.
- The comment says package hooks rewrite the marker without changing its birth.
- Under F1 (a), `REPORT_HEALTH_SHA256` changes in the same commit.

### Acceptance criteria

- [ ] Owner step, before the run: the owner reads `stat -c %W /run/reboot-required` (or any file under `/run`) on a Debian 13 host, and the output is pasted into this phase's Context.
- [ ] The pasted output shows non-zero. On 0, the phase stops and the owner hears the result.
- [ ] `grep -n '%W' scripts/report-health.sh` prints the `check_reboot` line.
- [ ] `make test-report-health` passes.
- [ ] `make check` passes (the digest contract under F1 a).

## Phase 8: The sysstat record is a product of provisioning

**Depends on**: 7; OP-F3 answered

### Context

- OP-C10. Evidence: maintenance step 4 reads a record no prerequisite or journey installs, so it fails on every journey-built host.
- `guides/host-history.md` (110 lines) — the verified sysstat settings, every-minute timer drop-in and debconf answer.
- Links to it: `guides/maintenance.md` step 4, `guides/monitoring.md` intro, `guides/host-report.md` Prerequisites, `reference/linux-services.md` (two), `reference/netcup.md` Metrics "Inside view" row, `README.md` server row.

### What to build

- Under F3 (a):
  - one `setup-server.sh` step writes `/etc/sysstat/sysstat`, the every-minute timer drop-in and the debconf answer;
  - it installs sysstat with `--force-confold`, sets `ENABLED` and starts the service;
  - the guide's five-row settings rationale becomes comments in the step;
  - host-audit checks the unit, the drop-in and `HISTORY=28`;
  - `guides/host-history.md` and its README row go;
  - links outside `reference/linux-services.md` retarget to its `#resource-usage`, netcup.md's Inside view row included;
  - linux-services.md's own two links (sysstat "installed per", "History, once … records it") name `setup-server.sh` instead.
- Under F3 (c): host-history.md joins maintenance.md's Prerequisites and the README Monitoring journey row.

### Acceptance criteria

- [ ] Probe (F3 a): the Ubuntu 26.04 sysstat package defaults are read, for example via `apt-get download sysstat` and `dpkg-deb -x`. The step works with them, or the step branches on the distro.
- [ ] F3 (a): `grep -rn 'host-history' . --include='*.md' --include='*.sh' --exclude-dir=docs` prints nothing, and `grep -n 'HISTORY=28' scripts/host-audit.sh` prints a line. F3 (c): `grep -n 'host-history' guides/maintenance.md` shows a Prerequisites line.
- [ ] The phase 4 dry-run command exits 0 and lists the sysstat step.
- [ ] `make check` passes (links and readme stages).

## Phase 9: The audit reads UDP listeners and only visible residue

**Depends on**: 8

### Context

- OP-C18, OP-C19. Evidence: `ss_flags=(-Htln)` skips UDP while Compose publishes `443/udp`; 5 residue checks look at tarball paths the Ubuntu toolchain never uses.
- `scripts/host-audit.sh` — section "listening TCP sockets"; `residue "gcc"`, `for path in /usr/local/go /usr/local/bin/node`, `.local/bin/nvim .local/lib/node_modules`; header item 4.

### What to build

- OP-C18: the listener section adds `ss -Huln` and prints public UDP listeners as a permanent `note` with the raw list. No default port change, no FAIL.
- OP-C19: the gcc, `/usr/local/go`, `/usr/local/bin/node`, `.local/bin/nvim` and `.local/lib/node_modules` checks go.
- OP-C19: header item 4 says "credentials and private keys in USERNAME's home FAIL" on a prod host.

### Acceptance criteria

- [ ] `grep -n 'Huln' scripts/host-audit.sh` prints a line, and `grep -n 'credentials and private keys in USERNAME' scripts/host-audit.sh` prints header item 4.
- [ ] `grep -n '/usr/local/go\|gcc' scripts/host-audit.sh` prints nothing.
- [ ] `make check` passes.

## Phase 10: Runbooks agree on cadence, drill, threshold and heartbeats

**Depends on**: 9

### Context

- OP-C11, OP-C12, OP-C13, OP-C17, OP-C16. Evidence: the 80 % rule sits in 5 places; monitoring keeps 3 heartbeats where report-health's `/fail` covers TLS.
- `guides/maintenance.md` — "The monthly checklist", "## Monthly checklist", step 4 "before next month", step 5 Expected, one mixed Verify block, `df -h /` row "under 80 %".
- `guides/backup-restore.md` — `scripts/netcup.sh snapshot-create` without arguments; drill step 2 `createdb … restore_drill`; "the live one differs only by a day of writes".
- `reference/linux-services.md` — "## Resource usage", two "≥ 80 %" rows, link `maintenance.md#monthly-checklist`.
- `guides/monitoring.md` — intro "TLS expiry", "3 heartbeats", TLS row, "## TLS-expiry heartbeat", Verify `cut -d' ' -f6- | sh`, "all four monitors", line 17 on `/fail`, `disk` drop-in.
- `templates/backup-postgres.sh` — header "Any failure → non-zero exit, no ping."; `error()`.

### What to build

- OP-C11: maintenance.md Verify splits into a server block and a laptop block (netcup read, HTTPS), as provision-server.md's Verify does.
- OP-C11: the cadence reads "every four weeks" in maintenance.md (intro, "the monthly reboot" sentence, heading, step 4) and linux-services.md's link.
- OP-C11: README Maintenance journey says "every four weeks"; the maintenance.md row says "four-weekly checklist".
- OP-C11: backup-restore.md shows `scripts/netcup.sh snapshot-create <server> <name>`.
- OP-C12: maintenance step 5 keeps its link; its Expected defers to the drill's own Expected. The drill's step 2 starts with `dropdb … --if-exists restore_drill`.
- OP-C13: linux-services.md#resource-usage states once: "Act at 80 % `Use%` in `df`; `sar -F` `%ufsused` reads higher by the root reserve."
- OP-C13: maintenance.md (step 4, `df` row) and monitoring.md's `disk` intro link that section without the figure. The drop-in code keeps its literal `80`.
- OP-C17: "Add a health check" gains a `tls` drop-in, beside `disk`. It runs the same two `openssl` commands and exits 1 with "certificate of <domain> expires within 7 days".
- OP-C17: the TLS-expiry section, its table row, its Verify line and every mention go: intro, "3 heartbeats", "all four monitors", "Backup, Health and TLS expiry".
- OP-C16: with `BACKUP_PING_URL` set, a failing backup posts its error line to `<URL>/fail` before exiting, through an EXIT trap. The header line says so.
- OP-C16: monitoring.md line 17 names both scripts.

### Acceptance criteria

- [ ] `grep -n -i 'month' guides/maintenance.md reference/linux-services.md` prints nothing, and `grep -n 'four' README.md` shows the Maintenance journey and row.
- [ ] `grep -n 'netcup.sh' guides/maintenance.md` shows only laptop-block lines.
- [ ] `grep -n 'dropdb.*--if-exists restore_drill' guides/backup-restore.md` prints a line.
- [ ] `grep -rn '80 %' guides/maintenance.md guides/monitoring.md` shows only drop-in code lines.
- [ ] `grep -n -i 'tls.expiry\|four monitors\|3 heartbeats' guides/monitoring.md` prints nothing, and `grep -n 'expires within 7 days' guides/monitoring.md` prints the `tls` drop-in line.
- [ ] `grep -n '/fail' templates/backup-postgres.sh` prints the trap line.
- [ ] `make check` passes (links stage catches the renamed anchor).

## Phase 11: Postgres upgrade steps and the off-host gap

**Depends on**: 10; the off-host section waits for OP-F4

### Context

- OP-C20, OP-C21, OP-C5. Evidence: the template mount moved in commit e5972bf, and 1 sibling project still runs pre-18 on the old path.
- `guides/postgres-upgrade.md` — "A maintenance window: the backend is down from the dump until the final deploy."; step 2 volume diff.
- `reference/netcup.md` — "Backups are the dumps of `[backup-restore.md](…)`".
- `guides/backup-restore.md` — "The dumps sit on the disk they protect, so losing the server loses them too."

### What to build

- OP-C20: step 2's diff also moves `postgres-data:/var/lib/postgresql/data` to `postgres-data:/var/lib/postgresql` when the old major is 17 or lower. No trim elsewhere (X53).
- OP-C21: the prerequisite reads "A maintenance window that ends before 03:00, when the backup cron runs: the backend is down from the dump until the final deploy."
- OP-C5: netcup.md's cell reads "Backups are the dumps of `[backup-restore.md](../guides/backup-restore.md)`, which share the server's fate until copied off the host."
- OP-F4 (a): backup-restore.md gains "## Copy the dumps off the host" (about 15 lines) and one Verify line:
  - a second `ssh-only` host (`INSTALL_DOCKER=false`, `netcup-firewall-ssh.json`) pulls `/opt/backups/postgres` daily;
  - the key is `restrict,command="rrsync -ro /opt/backups/postgres"`; the pull never uses `--delete`;
  - the pull pings its own heartbeat on success, created per monitoring.md's "Create a heartbeat".
- OP-F4 (b): nothing beyond OP-C5.

### Acceptance criteria

- [ ] `grep -n '/var/lib/postgresql/data' guides/postgres-upgrade.md` shows the step 2 diff.
- [ ] `grep -n '03:00' guides/postgres-upgrade.md` shows the prerequisite.
- [ ] `grep -n 'copied off the host' reference/netcup.md` prints a line.
- [ ] F4 (a): `grep -n 'rrsync -ro' guides/backup-restore.md` prints the key line.
- [ ] `make check` passes (prose and links stages).

## Phase 12: Reference pages hold only sourced, used facts

**Depends on**: 11

### Context

- OP-C22, OP-C23, OP-C24. Evidence: 3 claims lack support in their cited pages; 4 date stamps break "no dated entries"; no script calls the image, metrics or CCP endpoints.
- `guides/ipv6-only-vps.md` — "**netcup cannot add IPv4 later:**" bullet; "## Check Docker IPv6" five bullets and `cat /etc/docker/daemon.json` step.
- `reference/netcup.md` — Mail block row; stamps "(2026-11-27)", "(June 2026)", "(2026-10-05)", "retrieved 2026-10-04"; Rate limits, Image install and Metrics rows; `customScript` sentence; "## Metrics"; "## DNS records".
- `README.md` — netcup.md row "…, snapshots, DNS API".

### What to build

- OP-C22 (1): the "cannot add IPv4 later" bullet goes, with no replacement.
- OP-C22 (2): "Check Docker IPv6" keeps three sentences plus its Source line:
  - `setup-server.sh` makes new networks IPv6-only, and `host-audit.sh` checks it;
  - plain `docker run` needs a user-defined network;
  - existing networks change on `down` and `up`.
- OP-C22 (3): netcup.md's Mail block row says the policy drops SMTP in both directions, per netcup's firewall page.
- OP-C23: the four stamps go; no carve-out, no lint.
- OP-C24: the Rate limits, Image install and Metrics rows, the `customScript` sentence and the Metrics and DNS records sections go. The CCP API source link goes with them.
- OP-C24: linux-services.md gains one clause: netcup's metrics API lacks memory and filesystem fill, so the host records them.
- OP-C24: the README netcup.md row drops "DNS API".

### Acceptance criteria

- [ ] `grep -n 'cannot add IPv4\|daemon.json' guides/ipv6-only-vps.md` prints nothing.
- [ ] `grep -nE '20[0-9]{2}-[0-9]{2}|June 2026' reference/netcup.md` prints nothing.
- [ ] `grep -n 'ccp.netcup.net\|## Metrics\|customScript' reference/netcup.md` prints nothing, and `grep -n 'DNS API' README.md` prints nothing.
- [ ] `grep -n 'both directions' reference/netcup.md` prints the Mail block row, and `grep -n 'metrics API' reference/linux-services.md` prints the new clause.
- [ ] `make check` passes.

## Phase 13: Small corrections and the resolver contract

**Depends on**: 12

### Context

- OP-C27, OP-C28, OP-C32, OP-C33. Evidence: one dead branch; 3 resolver copies with no guard; 4 one-line defects; 4 residue groups.
- `scripts/netcup.sh — cmd_snapshot_create()` — `[[ "$(jq 'length' <<<"$checks")" -eq 0 ]] || error "snapshot not possible: $checks"`; netcup.md Snapshots row "answers an empty list when a snapshot is possible".
- `templates/netcup-firewall-{ssh,web}.json` — DNS-reply rule `sources`; `guides/ipv6-only-vps.md` — three `nameserver` addresses.
- `guides/monitoring.md` — two `sudo grep -q '^HEALTH_PING_URL=.'` lines; `templates/backup-postgres.sh` — `-mtime +"$RETENTION_DAYS"`; `templates/Caddyfile` line 2 names `Dockerfile.edge`; `scripts/setup-server.sh` — `adduser --disabled-password --gecos ""`.
- Placeholders `<user>` and "the deploy user": `guides/{backup-restore,monitoring,host-report,postgres-upgrade}.md`, `templates/backup-postgres.sh`, `guides/host-history.md` under F3 (c).
- `guides/provision-server.md` — last line "On Debian the stock `50unattended-upgrades` origins…", step 1, "All ship in Debian 13 `main`."; `guides/deploy.md` — "**Distributed self-hosted product run by third parties:**" paragraph; `scripts/host-audit.sh` — "a fixture dry run points it elsewhere".

### What to build

- OP-C27: `cmd_snapshot_create` drops the `length` check; the dispatch order stays. netcup.md's Snapshots note says the dry run answers HTTP 400 when a snapshot is impossible.
- OP-C28: a new contract, appended last: it fails when either policy's DNS `sources` differ from the `nameserver` addresses of ipv6-only-vps.md.
- OP-C32: monitoring.md uses `grep -qs` in both lines.
- OP-C32: backup-postgres.sh prunes with `-mtime +$((RETENTION_DAYS - 1))`.
- OP-C32: Caddyfile line 2 names `reverse-proxy/Dockerfile`.
- OP-C32: setup-server.sh uses `adduser --comment ""`.
- OP-C33 (1): `<username>` replaces `<user>` and "the deploy user" in the listed files.
- OP-C33 (2): provision-server.md's last line and deploy.md's "Distributed self-hosted product" paragraph go.
- OP-C33 (3): provision-server.md step 1 states the outcome, root reachable by key, with netcup as the example. "All ship in Debian 13 `main`." goes.
- OP-C33 (4): host-audit.sh drops "; a fixture dry run points it elsewhere".

### Acceptance criteria

- [ ] `grep -n 'length' scripts/netcup.sh` prints nothing, and `bash -n scripts/netcup.sh` exits 0.
- [ ] Changing one address in `templates/netcup-firewall-ssh.json` makes `scripts/check-repo.sh contracts` fail; reverted, it passes.
- [ ] `grep -n 'gecos\|grep -q ' scripts/setup-server.sh guides/monitoring.md` prints nothing, and `grep -n 'RETENTION_DAYS - 1' templates/backup-postgres.sh` prints a line.
- [ ] `grep -rn 'Distributed self-hosted\|fixture dry run\|Debian 13 `main`\|the deploy user\|<user>' guides scripts templates` prints nothing.
- [ ] `make check` passes.

## Phase 14: fail2ban leaves hosts with per-source penalties

**Depends on**: 13; OP-F5 (b) only. Under OP-F5 (a) this phase is void.

### Context

- OP-C25 (fork id OP-F5). Evidence: Debian 13 and Ubuntu 26.04 ship OpenSSH 10; key-only login is already audited.
- `scripts/setup-server.sh` — step 5 `jail.local`, `fail2ban` in the apt list, header items 5 and "restarts ssh, fail2ban and…", summary `fail2ban: active`.
- `scripts/host-audit.sh` — `section "fail2ban"`.
- `scripts/check-repo.sh — server_audit_contract()` — "fail2ban: the audited journalmatch tokens and limits are the jail's values".
- `templates/netcup-firewall-{web,ssh}.json` — "SSH; sshd takes keys only and fail2ban bans brute force".
- `README.md` — setup-server.sh row "(user, SSH, swap, UFW, fail2ban, Docker)".

### What to build

- Step 5, the package, the header mentions and the summary line leave setup-server.sh. Later steps keep their numbers, so "step 6b" referrers stay valid.
- host-audit reads `persourcepenalties` from `sshd -T`: ok when on, FAIL when off. The fail2ban section goes.
- The fail2ban part leaves `server_audit_contract`.
- Both policy descriptions read "SSH; sshd takes keys only and applies per-source penalties". No apostrophe (the netcup apostrophe contract).
- The README row drops "fail2ban".

### Acceptance criteria

- [ ] Owner step, before the run: the owner reads `sudo sshd -T | grep -i persourcepenalties` on the live host, and the output is pasted into this phase's Context.
- [ ] The pasted output shows `persourcepenalties` on. If it is absent, the phase stops and the owner hears the result.
- [ ] `git grep -n fail2ban -- ':!docs/plans'` prints nothing.
- [ ] `grep -n 'persourcepenalties' scripts/host-audit.sh` prints the check.
- [ ] `make check` passes (contracts and readme stages).
