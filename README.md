# 🏠 Homelab: production patterns on a repurposed laptop

[![CI](https://github.com/titanlancsak/homelab/actions/workflows/ci.yaml/badge.svg)](https://github.com/titanlancsak/homelab/actions/workflows/ci.yaml)
![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?logo=archlinux&logoColor=white)
![K3s](https://img.shields.io/badge/K3s-FFC61C?logo=k3s&logoColor=black)
![Flux](https://img.shields.io/badge/GitOps-Flux-5468FF?logo=flux&logoColor=white)
![Ansible](https://img.shields.io/badge/Ansible-EE0000?logo=ansible&logoColor=white)
![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)

An old Arch Linux laptop turned into a single-node Kubernetes platform, built
and operated the way a small production platform would be:
**everything as code, GitOps-driven, observable, backed up and restore-tested.**

> The laptop is the constraint, not the excuse: limited RAM, a battery that
> doubles as a UPS, a CPU that throttles with the lid closed. Each of those
> shows up in the design, monitoring and alerting below.

## Highlights

| Area | What's implemented |
|------|--------------------|
| **Provisioning** | Idempotent Ansible roles take a fresh Arch install to a running cluster: system upgrade, SSH hardening, kernel sysctls, nftables, fail2ban, lid-switch/suspend handling, battery charge limit, Tailscale, K3s, restic, Flux. Passes `ansible-lint` *production* profile. |
| **Kubernetes** | K3s with embedded etcd, secrets encryption at rest, API audit logging, CIS-style `protect-kernel-defaults`, Pod Security Admission labels per namespace, NetworkPolicies. |
| **GitOps** | Flux reconciles everything from this repo, with explicit `dependsOn` ordering (CRDs → configs → monitoring → apps), drift correction and pruning. Renovate opens PRs for chart and image updates. |
| **Ingress & TLS** | Traefik (bundled with K3s) with HTTP→HTTPS redirect, HSTS/security headers, TLS 1.2+. cert-manager runs a private root CA issuing a wildcard cert for `*.lab.home.arpa`. |
| **Remote access** | Tailscale (WireGuard) mesh VPN with split DNS and a /32 subnet route: every service works from anywhere at the same URL, with zero ports opened on the router ([details](docs/remote-access.md)). |
| **Observability** | kube-prometheus-stack (Prometheus, Alertmanager, Grafana, node-exporter), Loki + Grafana Alloy for pod logs **and** the host's systemd journal, Uptime Kuma for black-box checks. Custom **laptop dashboard** (CPU temperature, battery level/health, AC status, power draw). |
| **Alerting** | Custom rules for *running on battery* (power outage), low battery, battery wear, CPU overheating, stale backups and failed restore tests. |
| **Backups** | Nightly restic backups (etcd snapshot + PV data + K3s credentials) with retention, plus a **weekly automated restore test**. Both export Prometheus metrics. |
| **Security** | SOPS/age-encrypted secrets, a host firewall that coexists safely with K3s, fail2ban, Trivy config scanning and Gitleaks in CI, a pre-commit hook blocking unencrypted secrets. |
| **CI** | GitHub Actions: yamllint, ansible-lint + syntax check, kustomize build + kubeconform against Kubernetes and CRD schemas, ShellCheck, SOPS encryption check, Trivy, Gitleaks. |

## Architecture

```mermaid
flowchart TB
    subgraph Internet
        GH[(GitHub repo)]
        TSN[Tailscale coordination]
        OFF[(Offsite restic repo<br/>B2 / S3 / USB)]
    end

    subgraph Clients
        PHONE[Phone / laptop<br/>on LAN or tailnet]
    end

    subgraph Host["Arch Linux laptop (Ansible-managed)"]
        direction TB
        NFT[nftables table inet homelab<br/>+ fail2ban]
        TS[tailscaled]
        RESTIC[restic timers<br/>backup + restore test]

        subgraph K3s["K3s single node (embedded etcd)"]
            direction TB
            FLUX[Flux controllers]
            TRAEFIK[Traefik ingress<br/>wildcard TLS]
            CM[cert-manager<br/>private CA]

            subgraph Monitoring
                PROM[Prometheus] --> AM[Alertmanager]
                GRAF[Grafana]
                LOKI[Loki]
                ALLOY[Alloy]
                NE[node-exporter<br/>temps, battery, AC]
                KUMA[Uptime Kuma]
            end

            subgraph Apps
                VW[Vaultwarden]
                AG[AdGuard Home DNS]
                HP[Homepage]
            end
        end
    end

    GH -- pull every 1m --> FLUX
    FLUX -- applies --> TRAEFIK & CM & Monitoring & Apps
    PHONE -- HTTPS *.lab.home.arpa --> NFT --> TRAEFIK
    PHONE -- DNS :53 --> AG
    PHONE <-. WireGuard .-> TS
    TS <-.-> TSN
    TRAEFIK --> GRAF & VW & HP & KUMA & AG
    NE --> PROM
    ALLOY -- pod logs + journald --> LOKI
    GRAF --> PROM & LOKI
    RESTIC -- encrypted snapshots --> OFF
    RESTIC -- textfile metrics --> NE
```

### Reconciliation order

```mermaid
flowchart LR
    A[flux-system<br/>cluster-settings] --> B[infra-controllers<br/>namespaces, cert-manager, Traefik config]
    B --> C[infra-configs<br/>CA, wildcard cert, TLS store, middlewares]
    B --> S[secrets<br/>SOPS-decrypted]
    C --> D[monitoring-controllers<br/>Prometheus stack, Loki, Alloy, Uptime Kuma]
    S --> D
    D --> E[monitoring-configs<br/>alert rules, dashboards, PodMonitors]
    C --> F[apps<br/>Vaultwarden, AdGuard, Homepage]
    S --> F
```

## Services

| Service | URL | Purpose |
|---------|-----|---------|
| Homepage | `https://home.lab.home.arpa` | Start page with health status of every service |
| Grafana | `https://grafana.lab.home.arpa` | Dashboards and log exploration |
| Prometheus | `https://prometheus.lab.home.arpa` | Metrics, alert rules |
| Alertmanager | `https://alertmanager.lab.home.arpa` | Alert routing and silences |
| Uptime Kuma | `https://status.lab.home.arpa` | Black-box uptime monitoring |
| Vaultwarden | `https://vault.lab.home.arpa` | Bitwarden-compatible password manager |
| AdGuard Home | `https://adguard.lab.home.arpa` + DNS on `:53` | Network-wide ad/tracker blocking and local DNS |

## Repository layout

```
.
├── ansible/                    # Host provisioning
│   ├── inventory/              # hosts + group_vars (secrets.sops.yaml is encrypted)
│   ├── playbooks/              # site.yml, backup-now.yml
│   └── roles/                  # common, hardening, firewall, fail2ban, laptop,
│                               # tailscale, k3s, restic, flux
├── kubernetes/
│   ├── clusters/laptop/        # Flux entrypoint: Kustomizations + cluster-settings
│   ├── infrastructure/         # cert-manager, Traefik config, CA, TLS defaults
│   ├── monitoring/             # Prometheus stack, Loki, Alloy, Uptime Kuma, rules, dashboards
│   ├── apps/                   # Vaultwarden, AdGuard Home, Homepage
│   └── secrets/laptop/         # SOPS-encrypted Secrets
├── scripts/                    # bootstrap-secrets, validate-kubernetes, checks
├── docs/
│   ├── getting-started.md
│   ├── remote-access.md
│   ├── adr/                    # Architecture Decision Records
│   ├── runbooks/               # restore, disaster recovery, firewall debugging
│   └── examples/               # Let's Encrypt DNS-01, Alertmanager → ntfy
├── .github/workflows/ci.yaml
├── Makefile
└── renovate.json
```

## Quick start

```bash
sudo pacman -Syu --needed git ansible sops age openssl make
git clone https://github.com/titanlancsak/homelab.git && cd homelab
make secrets          # age key + encrypted secrets; commit & push them
make provision        # Ansible: Arch → hardened K3s node
GITHUB_TOKEN=... make provision   # (or --tags flux) bootstraps Flux GitOps
flux get kustomizations --watch
```

Full walkthrough: **[docs/getting-started.md](docs/getting-started.md)**.

## Design decisions

Each significant choice is recorded as an ADR:

1. [K3s instead of Docker Compose](docs/adr/0001-k3s-over-docker-compose.md)
2. [Flux for GitOps](docs/adr/0002-flux-for-gitops.md)
3. [Private CA and the `home.arpa` domain](docs/adr/0003-private-ca-and-home-arpa.md)
4. [SOPS + age for secrets](docs/adr/0004-sops-age-for-secrets.md)
5. [Host firewall in a dedicated nftables table](docs/adr/0005-dedicated-nftables-table.md)
6. [Restic backups with automated restore tests](docs/adr/0006-restic-with-restore-tests.md)
7. [Remote access with Tailscale split DNS and a /32 route](docs/adr/0007-remote-access-tailscale-split-dns.md)

A few smaller ones worth calling out:

- **No unattended upgrades.** Arch is rolling-release; automatic `pacman -Syu`
  is a classic way to break a box at 3 a.m. Upgrades happen through
  `make provision`, which upgrades first and then re-converges configuration.
- **`prefer-bundled-bin` in K3s** avoids iptables version skew between K3s and
  Arch's fast-moving userspace.
- **Laptop as UPS.** The battery gives free outage protection; the
  `LaptopOnBattery` alert turns that into an outage detector, and a charge
  limit (80% by default) keeps an always-plugged battery healthy.
- **Logs from the host, not just pods.** Alloy reads the systemd journal, so
  sshd, fail2ban, K3s and backup logs are searchable next to application logs.

## Operations

| Task | Command / doc |
|------|---------------|
| Re-converge host config | `make provision` |
| Validate everything locally | `make lint validate` |
| Run a backup + restore test now | `make backup` |
| GitOps status | `make flux-status` |
| Restore an app's data | [runbooks/restore-from-backup.md](docs/runbooks/restore-from-backup.md) |
| Rebuild from scratch | [runbooks/disaster-recovery.md](docs/runbooks/disaster-recovery.md) |
| Network troubleshooting | [runbooks/firewall-debugging.md](docs/runbooks/firewall-debugging.md) |

## Roadmap

- [ ] Alert notifications to phone via ntfy ([example](docs/examples/alertmanager-ntfy.yaml))
- [ ] Let's Encrypt DNS-01 with a real domain ([example](docs/examples/letsencrypt-cloudflare.yaml))
- [ ] Application-consistent backups (SQLite `.backup` hooks) and Velero for PV snapshots
- [ ] SLOs with Sloth/Pyrra for the user-facing apps
- [ ] Immich (photos) and Nextcloud once RAM allows
- [ ] Codify Tailscale ACLs, split DNS and route approval with Terraform
- [ ] Kyverno policies (signed images, required resource limits)
- [ ] Molecule tests for Ansible roles in CI
- [ ] Second node (Raspberry Pi / mini PC) to practise multi-node K3s and Longhorn
- [ ] Yearly disaster-recovery drill, documented with timings

## License

[MIT](LICENSE)
