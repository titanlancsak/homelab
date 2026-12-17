# ADR 0005: Host firewall in a dedicated nftables table

- **Status:** accepted
- **Date:** 2026-12

## Context
Arch's stock `nftables.service` loads `/etc/nftables.conf`, which starts with
`flush ruleset`, and runs `nft flush ruleset` on stop. K3s (kube-proxy,
flannel, network policy controller) programs its own rules through
iptables-nft. Flushing the ruleset silently breaks cluster networking.

## Decision
- Disable `nftables.service`.
- Manage a single `table inet homelab` from a dedicated systemd unit that
  only ever deletes and recreates **that** table.
- Input policy is drop; allow SSH/HTTP(S)/DNS from LAN CIDRs, selected ports
  over `tailscale0`, and pod/service CIDRs.
- Filter DNATed traffic (LoadBalancer services) in a forward chain, because
  it never traverses the input hook.

## Consequences
- ✅ Firewall reloads never disrupt Kubernetes.
- ✅ fail2ban adds its own table alongside, with no conflicts.
- ❌ Two places to look when debugging packet flow (our table + K3s chains);
  documented in the runbook.
