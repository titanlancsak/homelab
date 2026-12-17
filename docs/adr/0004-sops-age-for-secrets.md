# ADR 0004: SOPS + age for secrets

- **Status:** accepted
- **Date:** 2026-12

## Context
The repository is public, but Grafana, Vaultwarden, restic and Tailscale need
secrets. Options considered: Sealed Secrets, External Secrets + a vault,
Ansible Vault, SOPS.

## Decision
Use **SOPS with age** for both Kubernetes Secrets (decrypted by Flux) and
Ansible variables (decrypted by the `community.sops` vars plugin).

## Consequences
- ✅ One key and one tool for the whole repo; only values are encrypted, so
  diffs stay reviewable.
- ✅ No in-cluster secret store to run or bootstrap.
- ✅ CI fails if a `*.sops.yaml` file is committed unencrypted; Gitleaks scans history.
- ❌ The age private key is a single point of failure: it is backed up outside
  the laptop (password manager), as documented in the getting-started guide.
