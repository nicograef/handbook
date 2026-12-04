# PostgreSQL Backup and Restore

Set up the verified daily backup of a deployed stack, restore a dump, and prove the backups quarterly.

## Prerequisites

- The stack passes [deploy.md#verify](deploy.md#verify): a clone under `/opt/<project>`, owned by `<username>`.
- Its `.env` sets `COMPOSE_FILE`, so plain `docker compose` targets the production stack.
- The backup runs without `BACKUP_PING_URL`; [monitoring.md](monitoring.md) adds that heartbeat later.
- Every command runs as `<username>` in the clone:

```bash
cd /opt/<project>
```

## Daily backup

[backup-postgres.sh](../templates/backup-postgres.sh) takes, verifies and prunes the dumps; its header lists each step and setting.

1. **Create the backup directory**, owned by `<username>`:

   ```bash
   sudo install -d -o "$USER" -g "$USER" -m 0700 /opt/backups/postgres
   ```

   Expected: `ls -ld /opt/backups/postgres` shows `drwx------` and `<username>` as owner.

2. **Take one backup by hand:**

   ```bash
   scripts/backup-postgres.sh
   ```

   Expected: `Verified backup written: /opt/backups/postgres/backup-<timestamp>.dump`, then `Backup complete`.

3. **Schedule it daily at 03:00.** Open the crontab of `<username>` with `crontab -e`, not root's, and add:

   ```bash
   0 3 * * * /opt/<project>/scripts/backup-postgres.sh >> /opt/backups/postgres/backup.log 2>&1
   ```

   Expected: `crontab -l` prints the line.

The dumps sit on the disk they protect, so losing the server loses them too.

## Copy the dumps off the host

A second host pulls the dumps daily. Production holds no key to it, so a compromised production cannot reach the copies.
The second host is `ssh-only`: provisioned with `INSTALL_DOCKER=false` and `EXTRA_UFW_PORTS=''`, behind `netcup-firewall-ssh.json`.

1. **Create the pull key** on the second host, as its `<username>`:

   ```bash
   ssh-keygen -t ed25519 -N '' -C 'backup-pull@<backup-host>' -f ~/.ssh/backup-pull && cat ~/.ssh/backup-pull.pub
   ```

2. **Allow it read-only on production**: append one line to `~/.ssh/authorized_keys` of `<username>` there. `rrsync` ships with rsync.

   ```text
   restrict,command="rrsync -ro /opt/backups/postgres" ssh-ed25519 AAAA... backup-pull@<backup-host>
   ```

3. **Pull once by hand** on the second host and accept production's host key. The pull never uses `--delete`, so a wiped production wipes no copy.

   ```bash
   mkdir -p ~/backups/<project> && rsync -a -e "ssh -i $HOME/.ssh/backup-pull" <username>@<host>: ~/backups/<project>/
   ```

   Expected: `ls ~/backups/<project>` lists the same `backup-*.dump` files as production.

4. **Schedule the pull at 04:00**, after the 03:00 backup. [Create a heartbeat](monitoring.md#create-a-heartbeat) named Off-host copy, every 1 day, grace 3 h, then add to `crontab -e`:

   ```bash
   0 4 * * * rsync -a -e "ssh -i $HOME/.ssh/backup-pull -o BatchMode=yes" <username>@<host>: $HOME/backups/<project>/ && curl -fsS -m 10 <heartbeat-url> >/dev/null
   ```

   Expected: `crontab -l` prints the line, and the heartbeat turns **Up** after 04:00.

5. **Prune the copies** with a second crontab line. Thirty days outlast production's 14, so an unnoticed loss still leaves copies:

   ```bash
   30 4 * * * find $HOME/backups/<project> -maxdepth 1 -name 'backup-*.dump' -mtime +29 -delete
   ```

   Expected: `crontab -l` prints both lines.

## Restore

A restore replaces the live database with a dump. Use it after data loss or for a [roll back](deploy.md#roll-back).
A netcup snapshot is no backup ([why](../reference/netcup.md#snapshots-are-not-backups)). Take one from your laptop with `scripts/netcup.sh snapshot-create <server> <name>` as the step back right before risky host work.

1. **Pick the dump:** the newest one taken before the loss, or the pre-update dump a failed deploy printed.

   ```bash
   ls -t /opt/backups/postgres/backup-*.dump | head
   DUMP=/opt/backups/postgres/backup-<timestamp>.dump
   ```

   Expected: `ls -l "$DUMP"` shows the file.

2. **Stop the backend**, so no session holds the database open:

   ```bash
   docker compose stop backend
   ```

   Expected: `Container <project>-backend-1  Stopped`.

3. **Recreate the database and restore the dump.** The drop also removes tables a failed migration added:

   ```bash
   docker compose exec postgres sh -c 'dropdb -U "$POSTGRES_USER" --force "$POSTGRES_DB" && createdb -U "$POSTGRES_USER" "$POSTGRES_DB"'
   docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --single-transaction --exit-on-error' < "$DUMP"
   ```

   Expected: no output, exit 0. An error leaves the database empty; rerun this step from the same dump.

4. **Rebuild the planner statistics**, which `pg_dump` leaves out by default:

   ```bash
   docker compose exec postgres sh -c 'vacuumdb -U "$POSTGRES_USER" -d "$POSTGRES_DB" --analyze-in-stages'
   ```

   Expected: three `Generating ... optimizer statistics` lines.

5. **Start the backend:**

   ```bash
   docker compose start backend
   ```

   Expected: `docker compose ps backend` shows `(healthy)` within a minute.

## Restore drill

Run the drill quarterly. It restores the newest dump into a throwaway database and never touches the live one.
CI's `upgrade-path` job in [templates/ci.yml](../templates/ci.yml) proves the migrations; this drill proves the real dumps.

1. **Pick the newest dump:**

   ```bash
   DUMP="$(ls -t /opt/backups/postgres/backup-*.dump | head -1)"; echo "$DUMP"
   ```

   Expected: a dump from the last 24 hours.

2. **Restore it into a throwaway database:**

   ```bash
   docker compose exec postgres sh -c 'dropdb -U "$POSTGRES_USER" --if-exists restore_drill && createdb -U "$POSTGRES_USER" restore_drill'
   docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d restore_drill --exit-on-error' < "$DUMP"
   ```

   Expected: no output, exit 0.

3. **Count the rows of a table you know**, in the drill and in the live database:

   ```bash
   docker compose exec -T postgres sh -c 'for db in restore_drill "$POSTGRES_DB"; do
     psql -U "$POSTGRES_USER" -d "$db" -At -c "SELECT count(*) FROM <table>;"; done'
   ```

   Expected: two non-zero counts; the live one differs only by the writes since the dump.

4. **Record the outcome** next to the backups:

   ```bash
   echo "$(date +%F) restore drill OK, <table>=<count> from $(basename "$DUMP")" >> /opt/backups/postgres/restore-drills.log
   ```

   Expected: `tail -n 1 /opt/backups/postgres/restore-drills.log` prints the line.

5. **Drop the throwaway database:**

   ```bash
   docker compose exec postgres sh -c 'dropdb -U "$POSTGRES_USER" restore_drill'
   ```

   Expected: no output, exit 0.

## Verify

```bash
crontab -l | grep backup-postgres
find /opt/backups/postgres -name 'backup-*.dump' -mtime -1
tail -n 1 /opt/backups/postgres/restore-drills.log
```

Expected: the cron line, a dump younger than a day and a drill line from this quarter.

On the second host, never from production, which holds no key to it:

```bash
find ~/backups/<project> -name 'backup-*.dump' -mtime -1
```

Expected: a copy younger than a day.
