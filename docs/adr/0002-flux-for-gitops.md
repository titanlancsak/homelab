# ADR 0002: Flux for GitOps

- **Status:** accepted
- **Date:** 2026-12

## Context
Cluster state must be declared in Git and reconciled automatically. The two
CNCF-graduated options are Argo CD and Flux.

## Decision
Use **Flux**.

## Consequences
- ✅ Lighter footprint (no UI server, Redis or Dex): roughly 4 small controllers,
  which matters on a laptop with limited RAM.
- ✅ Native SOPS decryption and post-build variable substitution, so secrets
  and per-cluster settings need no extra plugins.
- ✅ `dependsOn` between Kustomizations gives explicit ordering
  (CRDs → configs → apps).
- ❌ No built-in web UI; status is read with the `flux` CLI or Grafana.
  Argo CD would be a better fit for a multi-team platform with a UI requirement.
