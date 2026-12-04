# PostgreSQL

Backup, restore and the restore drill: [backup-restore.md](../guides/backup-restore.md). Major upgrades: [postgres-upgrade.md](../guides/postgres-upgrade.md).

## Connect

The host has no `psql`; PostgreSQL and its client tools live only in the `postgres`
container. Run every query through it:

```bash
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT 1;"'
```

Single quotes keep `$POSTGRES_*` for the container's shell.

## Migrations with golang-migrate

### Forward-only

- Write only `.up.sql` files. The rollback restores the backup taken before the deploy: [Roll back](../guides/deploy.md#roll-back).
- A down migration that drops a column destroys data; the restore keeps it.
- Make each change additive, so the running release still works against the new schema.
- Never edit a migration that a release already shipped.
- The `upgrade-path` job in [templates/ci.yml](../templates/ci.yml) applies the previous
  release's migrations, then the current ones.

### Create a migration

```bash
migrate create -ext sql -dir database/migrations -seq add_users_table
rm database/migrations/*_add_users_table.down.sql
```

Install `migrate` with the `Install golang-migrate` step of [templates/ci.yml](../templates/ci.yml).
Export its `MIGRATE_VERSION` and `MIGRATE_SHA256` env values first; the step checks the download against the digest.

### Recover a dirty database

```bash
# "dirty database version" after failed migration
# → check which version is dirty, fix the SQL, then force
docker compose run --rm migrate version
docker compose run --rm migrate force <last-good-version>
```
