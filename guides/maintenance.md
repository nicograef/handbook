# Server Maintenance

The four-weekly checklist: apply upgrades, reboot, reclaim disk, then check that everything came back.
Image updates and roll back happen at deploy time: [deploy.md#update](deploy.md#update).

Unattended-upgrades installs patches but never reboots (see [`setup-server.sh`](../scripts/setup-server.sh)).
Kernel and libc updates take effect only after a reboot, so the four-weekly reboot is unconditional.
The health-ping heartbeat alerts once `/var/run/reboot-required` is 14 days old; the reboot clears it.

## Prerequisites

- SSH access as `<username>` to a server that passed [provision-server.md#verify](provision-server.md#verify).
- The app deployed per [deploy.md](deploy.md) in `/opt/<project>`, whose `.env` sets `COMPOSE_FILE`.
- A low-traffic window: the reboot drops all connections for about a minute.
- On netcup: the laptop's netcup CLI logged in ([netcup.md](../reference/netcup.md#auth)), and `<server>`, the server's id or name.

## Four-weekly checklist

1. **Rerun the provisioning**, which applies every pending upgrade, including held-back ones, and reinstalls `report-health`:

   ```bash
   git -C ~/r/handbook pull --ff-only && sudo ~/r/handbook/scripts/setup-server.sh
   ```

   Expected: the run ends with the `Setup complete` summary.

2. **Reboot inside the maintenance window:**

   ```bash
   sudo reboot
   ```

   Expected: the SSH session drops and the host is back within 30 to 60 s. Reconnect.
   Containers have `restart: unless-stopped`, so the stack starts on its own.

3. **Reclaim Docker's share of the disk.** List images, containers, volumes and build cache:

   ```bash
   docker system df
   ```

   Expected: four rows with a `RECLAIMABLE` column. A large figure is the cue to run `docker image prune -af`, as [Update](deploy.md#update) does.
   The `postgres-data` volume is **not** reclaimable and stays.

4. **Read four weeks of disk fill and memory** from the [sysstat record](../reference/linux-services.md#resource-usage), the oldest kept day against today:

   ```bash
   oldest="$(ls -tr /var/log/sysstat/sa[0-9][0-9] | head -n 1)"
   LC_ALL=C sar -F MOUNT -f "$oldest" | grep -E 'fsused|^Summary'; LC_ALL=C sar -F MOUNT | grep -E 'fsused|^Summary'
   LC_ALL=C sar -r -f "$oldest" | grep -E 'kbavail|^Average'; LC_ALL=C sar -r | grep -E 'kbavail|^Average'
   ```

   Expected: a `%ufsused` per mount and a `kbavail`, then and now.
   A mount that will reach the [disk threshold](../reference/linux-services.md#resource-usage) before the next pass needs action now.
   So does a `kbavail` that keeps falling; the same section names the fixes.

5. **Quarterly: run the [restore drill](backup-restore.md#restore-drill)** into a throwaway database.

   Expected: each drill step's own Expected. An actual disaster uses [Restore](backup-restore.md#restore) instead.

6. **Check the handbook's version pins**, once per round, on the laptop:

   ```bash
   make -C ~/r/handbook pins
   ```

   Expected: `all pins current`. Otherwise bump each listed pin and run the handbook's `make check-all test-dockerfiles`.

## Verify

Run the server block on the server, in `/opt/<project>`, and the laptop block in a handbook clone on your machine.
Sharp edges of these commands: [linux-services.md](../reference/linux-services.md).

```bash
test -f /var/run/reboot-required && echo "reboot required" || echo "no flag set"
systemctl --failed
docker compose ps
df -h /
# in your home, beside the last audit; the pulled clone's checks follow the handbook
cd ~
git -C ~/r/handbook pull --ff-only && sudo ~/r/handbook/scripts/host-audit.sh | tee "audit-$(hostname)-$(date +%F).txt"
diff <last-audit-file> "audit-$(hostname)-$(date +%F).txt"
```

```bash
curl -sI https://<domain> | head -1
# netcup only; its refresh token dies after 30 days unused, then needs scripts/netcup.sh login
scripts/netcup.sh firewall-get <server> | jq '{policies: [(.copiedPolicies + .userPolicies)[].name], ingressImplicitRule, egressImplicitRule, consistent}'
```

| Check | Passes when | Otherwise |
| --- | --- | --- |
| Reboot flag | `no flag set` | Reboot again; a kernel upgrade landed after the reboot |
| `systemctl --failed` | `0 loaded units listed.` | Read the unit's log: `sudo journalctl -u <unit> -b` |
| `docker compose ps` | Every service `Up`, `postgres` `(healthy)`; none `Restarting` or `Exit` | `docker compose logs <service>` |
| HTTPS | `HTTP/2 200`, or the deliberate `301`/`308` of a redirecting root | `docker compose logs reverse-proxy`; a hang means the proxy is down |
| netcup firewall | The netcup default policies, then `web-server` (`ssh-only` on a host serving nothing); `DROP_ALL` ingress, `ACCEPT_ALL` egress; `consistent` `true` | Re-run `firewall-attach` as [provision-server.md](provision-server.md#provision-over-ssh) does |
| `df -h /` | `Use%` under the [disk threshold](../reference/linux-services.md#resource-usage) | Run `docker image prune -af`, or grow the volume the same day |
| `host-audit.sh` | Ends with `no FAIL` | Rerun step 1; a `FAIL` line that names a command needs that command |
| `diff` | Only the timestamp line and readings you changed on purpose | Read the changed lines: a new key, login user or public port nobody added is an incident |

A full disk stops Postgres writes and breaks certificate renewal.

The audit's `/tmp` note matters on a box running builds or agents: `sudo systemctl mask tmp.mount`, then reboot.
The swap and tmpfs comments in [`setup-server.sh`](../scripts/setup-server.sh) explain why both matter.

## Troubleshooting

### After an OOM kill

Processes vanish, nothing is logged as failed, and `uptime` shows no reboot.

The kernel's own report is usually unreadable: `dmesg_restrict=1` on Debian, and
a user outside `adm`/`systemd-journal` sees no kernel lines. Three readings settle
it without root.

1. **Confirm it was an OOM, and whether a limit or the whole box ran out:**

   ```bash
   cat /sys/fs/cgroup/user.slice/user-$(id -u).slice/memory.events
   ```

   `oom_kill` counts kills since the cgroup was created, not since boot. A recreated
   `user-<uid>.slice` starts at zero. `max 0` and `high 0` beside a non-zero
   `oom_kill` mean **no cgroup limit was hit**. The machine itself ran out, so the
   fix is swap or less load.

2. **Find which unit died, and how big it got.** systemd writes a high-water mark
   when a scope exits, and it outlives every process in it:

   ```bash
   journalctl --since '1 day ago' | grep -E 'OOM killer|oom-kill|memory peak'
   ```

   The `Consumed … memory peak …` line names the culprit. One scope's peak against
   the machine's total is usually the whole diagnosis.

3. **Check whether the user manager itself died**, which turns one kill into the loss of every session:

   ```bash
   systemctl show user@$(id -u).service -p MainPID -p ActiveEnterTimestamp
   ```

   A start timestamp later than the kill means the manager was replaced, and everything in its slice went with it.

The manager dies when the OOM killer takes `systemd --user` itself, which runs with `OOMScoreAdjust=100`.
Its `KillMode=mixed` then kills the rest of the slice. Swap keeps the OOM killer off the manager.
`user@.service` runs with `OOMPolicy=continue`, so a kill inside it does not stop the unit.

Lingering covers the other path. tmux runs each pane in a `tmux-spawn-*.scope` under `user@<uid>.service`.
Without lingering, the last logout stops that unit and every pane, whatever `KillUserProcesses=` says.
An OOM kill that ends your SSH sessions then takes tmux with it.

[`setup-server.sh`](../scripts/setup-server.sh) turns lingering on.
