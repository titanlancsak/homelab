# Getting started

This guide takes a laptop from a fresh Arch Linux install to a running,
GitOps-managed homelab.

## 0. Hardware checklist

- Laptop on AC power, connected by **Ethernet** if possible (Wi-Fi works, but
  is less reliable for DNS serving).
- A **DHCP reservation** on your router so the laptop's LAN IP never changes.
- Optional: external USB disk for the restic repository.

## 1. Prerequisites on the laptop

```bash
sudo pacman -Syu --needed git ansible sops age openssl make
```

## 2. Fork/clone the repository

```bash
git clone https://github.com/<you>/homelab.git ~/homelab
cd ~/homelab
```

Review `ansible/inventory/group_vars/all/main.yml` (timezone, LAN CIDRs,
GitHub owner, restic repository) and `kubernetes/clusters/laptop/cluster-settings.yaml`
(domain, timezone).

## 3. Secrets

```bash
make secrets
```

This creates an age key at `~/.config/sops/age/keys.txt`, writes its public key
to `.sops.yaml`, and generates encrypted secrets. **Back up the age key and the
printed restic password in a password manager.** Then commit and push:

```bash
git add -A && git commit -m "chore: add encrypted secrets" && git push
```

## 4. Provision the host

```bash
make provision-check   # optional dry run
make provision         # prompts for your sudo password
```

Roles applied: `common → hardening → firewall → fail2ban → laptop → tailscale → k3s → restic → flux`.

## 5. Bootstrap GitOps

Create a fine-grained GitHub token for this repository with
*Administration: read/write* and *Contents: read/write*, then:

```bash
cd ansible
GITHUB_TOKEN=github_pat_xxx ansible-playbook playbooks/site.yml --tags flux --ask-become-pass
cd .. && git pull   # Flux committed its own manifests to the repo
```

Watch the cluster converge (5–10 minutes on first run):

```bash
flux get kustomizations --watch
kubectl get pods -A
```

## 6. DNS and trust

1. Point `*.lab.home.arpa` to the laptop's LAN IP. Either:
   - In AdGuard Home (after step 7): *Filters → DNS rewrites* →
     `*.lab.home.arpa` → `<laptop IP>`, then set the laptop IP as DNS server
     in your router's DHCP settings; or
   - Temporarily add lines to `/etc/hosts` on your client:
     `192.168.1.50 home.lab.home.arpa grafana.lab.home.arpa vault.lab.home.arpa ...`
2. Export the root CA and import it on each device (browser/OS trust store):
   ```bash
   kubectl -n cert-manager get secret homelab-root-ca -o jsonpath='{.data.ca\.crt}' | base64 -d > homelab-root-ca.crt
   # Arch: sudo trust anchor homelab-root-ca.crt
   ```

## 6b. Access from anywhere (Tailscale)

Follow [remote-access.md](remote-access.md): approve the laptop's /32 route
and add a split-DNS nameserver for `lab.home.arpa` in the Tailscale admin
console. Then every service works from your phone on mobile data.

## 7. First-run setup of apps

| URL | What to do |
|-----|------------|
| `https://adguard.lab.home.arpa` | Run the wizard. Keep the admin web interface on **port 3000** and DNS on port 53. |
| `https://vault.lab.home.arpa` | Create your account, then set `VAULTWARDEN_SIGNUPS_ALLOWED: "false"` in `cluster-settings.yaml` and push. |
| `https://status.lab.home.arpa` | Create the Uptime Kuma admin user and add monitors. |
| `https://grafana.lab.home.arpa` | Log in as `admin` (password: `sops -d kubernetes/secrets/laptop/grafana-admin.sops.yaml`). Open *Homelab → Laptop host*. |
| `https://home.lab.home.arpa` | Homepage dashboard linking everything. |

## 8. Verify backups

```bash
make backup
systemctl list-timers 'restic-*'
journalctl -u restic-restore-test.service -n 20
```

The *Last backup* and *Last restore test* panels in Grafana should turn green.
