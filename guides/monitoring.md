# External Monitoring with Better Stack

Stand up external monitoring for a single-VPS stack on [Better Stack](https://betterstack.com/)'s free plan.
One HTTPS uptime monitor watches the site; cron heartbeats watch backup, the off-host copy and server health.
On-host history and a read-only report: [linux-services.md](../reference/linux-services.md#resource-usage), [host-report.md](host-report.md).

## Prerequisites

- The stack passes [deploy.md#verify](deploy.md#verify), with its clone and `.env` under `/opt/<project>`.
- The daily backup cron installed per [backup-restore.md#daily-backup](backup-restore.md#daily-backup).
- SSH access as `<username>`, with `sudo` for `/etc/default/report-health` and `/etc/report-health.d/`.
- A Better Stack account on the free plan, with email alerts and optionally Slack configured once.
- Free plan room: the stack uses 1 monitor and 3 heartbeats, of 10 each.

Every heartbeat is a dead-man's switch: its job pings the URL only after full success.
A failure, a dead cron or a dead box withholds the ping, and the missed window alerts.
[report-health.sh](../scripts/report-health.sh) and [backup-postgres.sh](../templates/backup-postgres.sh) also post their failure to the URL's `/fail`, which alerts at once.

Heartbeat URLs are secrets and per-server configuration, so they never enter the repository.

| Heartbeat | Every | Grace | URL lives in | Pinged by |
| --------- | ----- | ----- | ------------ | --------- |
| Backup | 1 day | 3 h | `BACKUP_PING_URL` in `/opt/<project>/.env` | [backup-postgres.sh](../templates/backup-postgres.sh) |
| Health | 1 day | 3 h | `HEALTH_PING_URL` in `/etc/default/report-health` | [scripts/report-health.sh](../scripts/report-health.sh) |
| Off-host copy | 1 day | 3 h | the second host's crontab | the pull of [backup-restore.md](backup-restore.md#copy-the-dumps-off-the-host) |

## Create a heartbeat

1. In Better Stack, open **Heartbeats → Create heartbeat**. Name it after its table row, set **Expect a heartbeat every** and the grace period from the table, then save.
   Expected: the heartbeat shows **Pending**, and its detail page shows the secret URL.

Source: [Better Stack heartbeat docs](https://betterstack.com/docs/uptime/cron-and-heartbeat-monitor/).

## Backup heartbeat

1. [Create a heartbeat](#create-a-heartbeat) from the Backup row.
   Expected: a Pending heartbeat and its `<heartbeat-url>`.
2. Append the URL to the Compose `.env`:

   ```bash
   echo 'BACKUP_PING_URL=<heartbeat-url>' >> /opt/<project>/.env
   ```

   Expected: `grep '^BACKUP_PING_URL=' /opt/<project>/.env` prints the line once.

## Health heartbeat

Provisioning writes `/etc/default/report-health` when it was given `HEALTH_PING_URL`.
That heartbeat then exists already; reuse it instead of creating a second one.

1. Check whether provisioning stored a URL:

   ```bash
   sudo grep -qs '^HEALTH_PING_URL=.' /etc/default/report-health && echo "health URL set"
   ```

   Expected: `health URL set` means this section is done; no output means continue with the next step.
2. [Create a heartbeat](#create-a-heartbeat) from the Health row.
   Expected: a Pending heartbeat and its `<heartbeat-url>`.
3. Write the URL to the defaults file, readable by root only:

   ```bash
   echo 'HEALTH_PING_URL="<heartbeat-url>"' | sudo tee /etc/default/report-health >/dev/null
   sudo chmod 600 /etc/default/report-health
   ```

   Expected: `sudo cat /etc/default/report-health` prints the line.

## Add a health check

Each drop-in in `/etc/report-health.d/` adds one check to the built-in ones.
The header of [report-health.sh](../scripts/report-health.sh) lists those and holds the drop-in contract.

1. Write a drop-in, owned by root and executable. This one, `disk`, fails at the [disk threshold](../reference/linux-services.md#resource-usage):

   ```bash
   sudo install -d -m 755 /etc/report-health.d
   sudo tee /etc/report-health.d/disk >/dev/null <<'EOF'
   #!/usr/bin/env bash
   full="$(df -Pl -x tmpfs -x devtmpfs -x efivarfs -x overlay -x squashfs | awk 'NR > 1 && $5 + 0 >= 80 { printf " %s %s", $6, $5 }')"
   [[ -z "$full" ]] || { echo "80 % full or more:$full"; exit 1; }
   echo "every local filesystem under 80 %"
   EOF
   sudo chmod 755 /etc/report-health.d/disk
   ```

   Expected: `sudo report-health --check-only` prints one `ok` line per check, `disk` among them, and exits 0.

2. Add `tls`, which fails once the certificate the live `:443` endpoint serves has 7 days or less left.
   A failed renewal then fails the health ping.

   ```bash
   sudo tee /etc/report-health.d/tls >/dev/null <<'EOF'
   #!/usr/bin/env bash
   cert="$(openssl s_client -connect <domain>:443 -servername <domain> </dev/null 2>/dev/null | openssl x509 2>/dev/null)" \
     || { echo "no certificate read from <domain>:443"; exit 1; }
   openssl x509 -noout -checkend 604800 <<<"$cert" >/dev/null || { echo "certificate of <domain> expires within 7 days"; exit 1; }
   echo "certificate of <domain> valid for more than 7 days"
   EOF
   sudo chmod 755 /etc/report-health.d/tls
   ```

   Expected: `sudo report-health --check-only` prints an `ok` line for `tls`.

The same shape fits the other host checks worth a page:

- Failed units: `systemctl --failed --plain --no-legend` prints one line per failed unit.
- Memory pressure: `/proc/pressure/memory` reports [PSI](https://docs.kernel.org/accounting/psi.html), the share of time tasks stalled on memory.

## Uptime monitor

1. In Better Stack, create a monitor on `https://<domain>` with a 3-minute check frequency.
   Expected: the monitor turns **Up** within a few minutes.

## Verify

Fire every heartbeat once by hand, as `<username>`:

```bash
cd /opt/<project>
# backup: a full verified backup, then the ping
scripts/backup-postgres.sh
# health checks: one line per check, no ping
sudo report-health --check-only && echo "health checks pass"
# health: runs the daily check, see the report-health.sh header
sudo grep -qs '^HEALTH_PING_URL=.' /etc/default/report-health && sudo report-health && echo "health ping sent"
```

Expected: the backup run logs `Pinging BACKUP_PING_URL…`, then `Backup complete`.
The check run prints one `ok` line per check and `health checks pass`.
Every other command prints its `... ping sent` line.

The Better Stack dashboard then shows all three monitors **Up**: Uptime, Backup and Health.

To prove alerting end to end, withhold the health ping for one cycle, then restore it:

```bash
sudo mv /etc/default/report-health /etc/default/report-health.off
# wait for the Health heartbeat's alert email, at most 27 hours
sudo mv /etc/default/report-health.off /etc/default/report-health
```

Expected: the alert email arrives, and the next daily ping resolves the incident.
