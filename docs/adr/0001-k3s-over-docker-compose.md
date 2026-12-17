# ADR 0001: K3s instead of Docker Compose

- **Status:** accepted
- **Date:** 2026-12

## Context
The homelab runs on a single repurposed laptop. Docker Compose is the simplest
way to run a handful of containers, but the project's goal is to practise the
tooling used in production platform teams.

## Decision
Run a single-node **K3s** cluster with embedded etcd.

## Consequences
- ✅ Same primitives as production: Deployments, Ingress, NetworkPolicy, PVCs,
  Helm, operators, GitOps.
- ✅ K3s bundles Traefik, ServiceLB, local-path storage and metrics-server in
  one ~70 MB binary; the control plane uses ~500 MB RAM.
- ✅ Embedded etcd provides scheduled snapshots, which the backup job ships offsite.
- ❌ More moving parts than Compose; debugging needs `kubectl` knowledge.
- ❌ Single node means no HA. Accepted: this is a lab, and the recovery
  story (rebuild with Ansible + Flux + restic) is part of what is demonstrated.
