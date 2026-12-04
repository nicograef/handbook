# IPv6-only VPS (DNS64/NAT64 + Docker IPv6)

Makes an IPv6-only Debian/Ubuntu VPS, such as netcup's IPv6-only tariff, fully usable.
Two gaps need closing:

- Some services are still IPv4-only.
- Docker's default bridge gives containers IPv4-only NAT. With no IPv4 route on the host, containers have **no egress at all**.

## Prerequisites

- IPv6-only Debian/Ubuntu VPS with sudo access
- [provision-server.md](provision-server.md) done up to its dotfiles clone for the resolvers, and through its Verify for the rest
- The DNS64 resolvers stay manual, since they are a third-party trust decision

## Set DNS64 resolvers

The free public DNS64/NAT64 service at <https://nat64.net> reaches IPv4-only services.
Its resolvers synthesize AAAA records for IPv4-only hosts and relay traffic through a NAT64 gateway.

1. **Write the three resolvers to `resolv.conf`:**

   ```bash
   printf 'nameserver 2a01:4f9:c010:3f02::1\nnameserver 2a01:4f8:c2c:123f::1\nnameserver 2a00:1098:2c::1\n' \
     | sudo tee /etc/resolv.conf
   ```

   Expected: `tee` echoes the three `nameserver` lines.

2. **Optional: lock the file** against future DNS managers:

   ```bash
   sudo chattr +i /etc/resolv.conf
   ```

   Expected: no output. The netcup Debian image does not regenerate `resolv.conf` at boot, so this guards only against later installs.

IPv4-bound traffic transits a best-effort third-party gateway; TLS keeps its content protected.
For full control, tunnel via WireGuard to one of your dual-stack hosts instead.

## Check Docker IPv6

[`setup-server.sh`](../scripts/setup-server.sh) makes every new Docker network IPv6-only, and [`host-audit.sh`](../scripts/host-audit.sh) checks it.
Plain `docker run` needs a user-defined network, since the default bridge keeps a dead IPv4 path.
Existing networks change only when `docker compose down && docker compose up -d` recreates them.

Source: <https://docs.docker.com/engine/daemon/ipv6/>

## Limits (no on-box workaround)

- **Inbound from IPv4-only clients:** the box is invisible to them.
  Front HTTP(S) with Cloudflare proxying (free tier); other ports have no easy equivalent.
- **GitHub-hosted Actions runners have no outbound IPv6**, so CI cannot SSH or rsync to the box directly.
  Use a self-hosted runner or a tunnel such as Tailscale or Cloudflare Tunnel.

## Verify

```bash
cat /etc/resolv.conf
curl -sI https://github.com | head -1
docker network create v6check > /dev/null
docker run --rm --network v6check alpine wget -qO- https://deb.debian.org > /dev/null && echo container-net-ok
docker network rm v6check > /dev/null
```

| Check | Expected |
| --- | --- |
| `resolv.conf` | The three `nameserver` lines from [Set DNS64 resolvers](#set-dns64-resolvers) |
| `curl github.com` | `HTTP/2 200`, reached via NAT64 |
| `docker run` | `container-net-ok`: the container reached a dual-stack host from an IPv6-only user-defined network |

The `v6check` network has the same shape Compose creates.
