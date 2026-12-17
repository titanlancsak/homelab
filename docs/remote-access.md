# Remote access over Tailscale

Goal: open `https://grafana.lab.home.arpa` (and every other service) from a
phone on 4G or a laptop in a café exactly as at home, with **no ports opened on
the router** and **one DNS answer** that works everywhere.

## How it works

```mermaid
sequenceDiagram
    participant C as Phone (tailnet, away from home)
    participant TS as Tailscale (MagicDNS)
    participant AG as AdGuard Home on laptop (100.x:53)
    participant T as Traefik on laptop (192.168.1.50:443)

    C->>TS: grafana.lab.home.arpa?
    TS->>AG: split DNS: *.lab.home.arpa → laptop
    AG-->>C: 192.168.1.50 (DNS rewrite)
    C->>T: HTTPS to 192.168.1.50 via WireGuard (/32 subnet route)
    T-->>C: Grafana (wildcard cert from homelab CA)
```

1. **AdGuard Home** answers `*.lab.home.arpa` with the laptop's LAN IP (a DNS rewrite).
2. **Tailscale split DNS** sends only `lab.home.arpa` queries from tailnet
   devices to AdGuard on the laptop's Tailscale IP (`100.x.y.z`).
3. The laptop **advertises its own LAN IP as a /32 route** (Ansible:
   `tailscale_advertise_lan_ip`). Away from home, packets to that IP travel
   through WireGuard to the laptop; at home they go straight over the LAN.
4. The host firewall accepts 22/80/443/6443 and DNS on `tailscale0`; DNATed
   traffic from `tailscale0` to Traefik/AdGuard is allowed in the forward chain.

A /32 (instead of the whole LAN subnet) avoids clashes with remote networks
that also use `192.168.1.0/24`, and exposes nothing else on the home network.

## One-time setup

1. Run `make provision`. The last Tailscale task prints the laptop's
   Tailscale IP and the advertised route.
2. In the [Tailscale admin console → Machines](https://login.tailscale.com/admin/machines),
   open `homelab` → *Edit route settings* → approve `192.168.1.50/32`.
   While there, *Disable key expiry* for this server.
3. In [DNS settings](https://login.tailscale.com/admin/dns):
   *Add nameserver → Custom* → the laptop's Tailscale IP → enable
   **Restrict to domain** → `lab.home.arpa`. Keep MagicDNS enabled.
4. In AdGuard Home → *Filters → DNS rewrites*: `*.lab.home.arpa` → laptop LAN IP.
5. Clients: install Tailscale and log in. iOS, Android, macOS and Windows accept
   subnet routes automatically; Linux clients need `sudo tailscale set --accept-routes`.
6. Import `homelab-root-ca.crt` on each device (see getting-started).

## Verify from a remote device (e.g. phone on 4G)

```bash
nslookup grafana.lab.home.arpa      # → 192.168.1.50
curl -I https://grafana.lab.home.arpa
```

If DNS resolves but HTTPS times out, the /32 route is probably not approved.
