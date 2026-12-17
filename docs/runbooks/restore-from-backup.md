# Runbook: restore data from backup

## Restore a single application's volume

```bash
sudo -i
set -a; . /etc/restic/restic.env; set +a

restic snapshots --tag scheduled            # pick a snapshot ID
kubectl -n vaultwarden scale deploy/vaultwarden --replicas=0

# local-path volumes live in /var/lib/rancher/k3s/storage/<pvc-uid>_<ns>_<pvc-name>
PV_DIR=$(ls -d /var/lib/rancher/k3s/storage/*_vaultwarden_vaultwarden-data)
restic restore <snapshot-id> --target / --include "${PV_DIR}"

kubectl -n vaultwarden scale deploy/vaultwarden --replicas=1
```

If the PVC was recreated (new UID), restore to a temporary directory and copy
the contents into the new volume directory instead.

## Restore the whole cluster state (etcd)

```bash
sudo systemctl stop k3s
restic restore latest --target / --include /var/lib/rancher/k3s/server/db/snapshots
sudo k3s server --cluster-reset \
  --cluster-reset-restore-path=/var/lib/rancher/k3s/server/db/snapshots/<snapshot-file>
sudo systemctl start k3s
```

## Verify
- `kubectl get pods -A` — everything Running.
- Grafana → *Laptop host* dashboard → *Last backup* is green.
