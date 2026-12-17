# ADR 0006: Restic backups with automated restore tests

- **Status:** accepted
- **Date:** 2026-12

## Context
All state lives on one laptop SSD: PersistentVolumes (local-path), etcd and
the K3s server CA. Kubernetes manifests are already in Git.

## Decision
- A nightly systemd timer takes an etcd snapshot and runs `restic backup` of
  PV data, etcd snapshots and K3s server credentials, then prunes
  (7 daily / 4 weekly / 6 monthly).
- A weekly timer runs `restic check --read-data-subset` and restores a canary
  file plus the latest etcd snapshot into a scratch directory, verifying both.
- Both jobs write Prometheus metrics (node-exporter textfile collector);
  alerts fire when a backup is older than 26 h or a restore test fails.

## Consequences
- ✅ Backups are proven restorable every week, not just assumed.
- ✅ Repository backend is configurable (USB disk, Backblaze B2, any S3).
- ❌ PV data is crash-consistent, not application-consistent. SQLite (Vaultwarden)
  tolerates this thanks to WAL, but app-aware dumps are on the roadmap.
