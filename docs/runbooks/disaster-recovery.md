# Runbook: rebuild from scratch (laptop dead or reinstalled)

Target: back to a working homelab in under an hour, using only Git, the age
key and the restic repository.

1. Install Arch Linux (any recent ISO, `archinstall` is fine) with an admin
   user in the `wheel` group, NetworkManager and `sudo`.
2. Restore the age key to `~/.config/sops/age/keys.txt` from your password manager.
3. `sudo pacman -S --needed git ansible sops age` and clone this repository.
4. Run the playbook **with the restic repository reachable** (USB disk
   mounted or cloud credentials in the SOPS file):
   `make provision`
5. Before Flux recreates the apps, restore volumes and K3s credentials:
   ```bash
   sudo systemctl stop k3s
   sudo -i bash -c 'set -a; . /etc/restic/restic.env; set +a; restic restore latest --target /'
   ```
   Then reset the cluster from the restored etcd snapshot as described in
   [restore-from-backup.md](restore-from-backup.md#restore-the-whole-cluster-state-etcd).
6. Bootstrap Flux (`GITHUB_TOKEN=... make provision` or the `flux` tag only).
   Flux reinstalls everything from Git; PVCs bind to the restored data.
7. Check `flux get kustomizations` and the Grafana dashboards.

Practise this once a year (or on a VM) and note how long it took.
