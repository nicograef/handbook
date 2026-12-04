# Deploy

Take a provisioned server to a running app with TLS, update it, and roll it back.

## Prerequisites

- The server passes [provision-server.md#verify](provision-server.md#verify), plus [ipv6-only-vps.md](ipv6-only-vps.md) on an IPv6-only box.
- DNS for `<domain>` and `www.<domain>` on a dual-stack server: an A record, and an AAAA record or none. Any AAAA record must point at this server too, since Let's Encrypt prefers IPv6.
- DNS on an IPv6-only server: an AAAA record only. IPv4-only clients cannot reach it.
- A release tag `v<X.Y.Z>` pushed with `make prod-release`, and its [release.yml](../templates/release.yml) run green.
- `docker-compose.prod.yml` in git pins every app image (backend, edge, migrate) to that `v<X.Y.Z>`, bumped as in [Update](#update).
- The project repo holds [docker-compose.prod.yml](../templates/docker-compose.prod.yml) and `reverse-proxy/`, as [new-project.md](new-project.md#copy-the-production-files) copies them. The edge image bakes in its Caddyfile.
- Placeholders: `<username>` and `<host>` from provisioning, `<owner>/<project>` the GitHub repo, `<github-user>` your GitHub login.

## First deploy

Run every step on the server as `<username>`, logged in with `ssh <username>@<host>`. Sharp edges: [linux-services.md](../reference/linux-services.md).

1. **Create the project directory**, owned by you. Expected: `ls -ld /opt/<project>` shows `<username> <username>`.

   ```bash
   sudo install -d -o "$USER" -g "$USER" -m 0750 /opt/<project>
   ```

2. **Add a read-only deploy key**: paste the printed line under the repo's Settings → Deploy keys, **Allow write access** off. Expected: the key is listed as read-only ([GitHub deploy keys](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/managing-deploy-keys)).

   ```bash
   ssh-keygen -t ed25519 -N '' -C '<project>-deploy@<host>' -f ~/.ssh/<project>-deploy
   cat ~/.ssh/<project>-deploy.pub
   ```

3. **Clone the repo** with that key; `git pull` keeps using it. Expected: ssh asks once to trust github.com; accept only [GitHub's published fingerprint](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints).

   ```bash
   git clone -c core.sshCommand="ssh -i $HOME/.ssh/<project>-deploy -o IdentitiesOnly=yes" \
     git@github.com:<owner>/<project>.git /opt/<project> && cd /opt/<project>
   ```

4. **Log in to the registry** with a classic personal access token scoped to `read:packages` only. GitHub Packages accepts no other token type ([Container registry docs](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)).
   Expected: `Login Succeeded`; Docker keeps the token in `~/.docker/config.json`.

   ```bash
   read -rs GHCR_TOKEN   # paste the token, press Enter
   printf '%s' "$GHCR_TOKEN" | docker login ghcr.io -u <github-user> --password-stdin; unset GHCR_TOKEN
   ```

5. **Create `.env`** readable by you only, then set every `<placeholder>`; the ping URLs follow in [monitoring.md](monitoring.md).
   Expected: `docker compose config --images` lists `ghcr.io/<owner>/<project>-backend:v<X.Y.Z>`, so plain `docker compose` targets production.

   ```bash
   cp .env.example .env && chmod 600 .env
   ```

   ```diff
   -# COMPOSE_FILE=docker-compose.prod.yml
   +COMPOSE_FILE=docker-compose.prod.yml
   ```

6. **Confirm the Compose file and the edge image** name your project and domain. Expected: each comment's result.
   Fix a mismatch in git on your machine; a Caddyfile fix needs a new release. The server edits no tracked file.
   Plain `docker run` keeps the check from creating the project volumes, which `prod-init.sh` reads as an earlier install.

   ```bash
   docker compose config | head -1                  # name: <project>
   docker run --rm "$(docker compose config --images | grep -- '-edge:')" grep -c '<domain>' /etc/caddy/Caddyfile   # 3 or more
   ```

7. **Deploy the release.** The [prod-init.sh](../templates/prod-init.sh) header lists every check and step it runs. The `migrate` service applies pending migrations before `backend` starts. Expected: the last lines read `Deployed v<X.Y.Z> — https://<domain>`, exit 0.

   ```bash
   DOMAIN=<domain> make prod-deploy
   ```

8. **Schedule the backup** per [backup-restore.md#daily-backup](backup-restore.md#daily-backup). Expected: `crontab -l` shows the backup line.

## Update

The server builds nothing and never pulls on a schedule; a deploy is the only moment images change.
The `migrate` service applies pending migrations before `backend` starts.
`postgres` uses a major-series tag; the edge image's `caddy` base is pinned exactly.

**Distributed self-hosted product run by third parties:** the version lives in the operator's `.env`.
Images are exact pins, including `postgres`, bumped by Dependabot.
The product ships its own update script with a downgrade guard, replacing `make prod-deploy`.

1. **Bump every app image tag** in `docker-compose.prod.yml` on your machine, then commit and push. `prod-init.sh` refuses a mixed set.
   Expected: `git log -1 --stat` names `docker-compose.prod.yml`.

   ```diff
   -    image: ghcr.io/<owner>/<project>-migrate:v<X.Y.Z>
   +    image: ghcr.io/<owner>/<project>-migrate:v<X.Y.Z+1>
   -    image: ghcr.io/<owner>/<project>-backend:v<X.Y.Z>
   +    image: ghcr.io/<owner>/<project>-backend:v<X.Y.Z+1>
   -    image: ghcr.io/<owner>/<project>-edge:v<X.Y.Z>
   +    image: ghcr.io/<owner>/<project>-edge:v<X.Y.Z+1>
   ```

2. **Pull, deploy and prune** on the server. Expected: `Deployed v<X.Y.Z+1> — https://<domain>`, then `Total reclaimed space`.
   `Downgrade refused` changes nothing; follow [Roll back](#roll-back).

   ```bash
   cd /opt/<project> && git pull --ff-only && DOMAIN=<domain> make prod-deploy && docker image prune -af
   ```

> `docker volume prune --all` and `docker compose down --volumes` delete the database; only a human decides that.

## Roll back

A failed update prints the pre-update dump and the tag to return to.
To undo a healthy update, restore the newest dump taken before it; rows written since are lost.

1. **Revert the tag bump** in git on your machine and push it. Expected: `git show --stat` names `docker-compose.prod.yml`.

   ```bash
   git revert <bump-commit> && git push
   ```

2. **Pull the old images** on the server, before the restore stops the backend. Expected: `docker compose pull` exits 0.

   ```bash
   cd /opt/<project> && git pull --ff-only && docker compose pull
   ```

3. **Restore the pre-update dump** per [backup-restore.md#restore](backup-restore.md#restore), skipping the final `start backend`.
   Expected: `pg_restore` exits 0. The dump must come from the release you return to, or earlier.

4. **Deploy with the override.** `ROLLBACK=1` asserts step 3 happened and lifts the downgrade guard once.
   Expected: a `ROLLBACK=1` warning block, then `Deployed v<X.Y.Z> — https://<domain>`, exit 0.

   ```bash
   ROLLBACK=1 DOMAIN=<domain> make prod-deploy
   ```

## Verify

```bash
cd /opt/<project>                                        # each comment states the expected result
docker compose ps --format '{{.Service}}: {{.Status}}'   # every service Up, each healthcheck (healthy)
curl -sI https://<domain> | head -1                      # HTTP/2 200
curl -sI http://<domain> | head -1                       # 301 or 308, redirect to HTTPS
cat .deploy-state                                        # deployed=v<X.Y.Z>, empty attempted= and predump=
echo | openssl s_client -connect <domain>:443 -servername <domain> 2>/dev/null | openssl x509 -noout -issuer -enddate   # issuer Let's Encrypt, notAfter ahead
```

## Troubleshooting

```bash
docker compose pull            # "denied": the token expired or lacks read:packages; log in again
getent ahosts <domain>; ip -brief address                        # ACME fails: DNS must name this server
docker compose logs reverse-proxy | grep -i error                # ACME fails: the error names the challenge
```
