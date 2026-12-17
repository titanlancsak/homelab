# Runbook: debugging network access

```bash
sudo nft list table inet homelab          # our host firewall
sudo nft list tables                      # K3s / fail2ban tables live alongside
sudo journalctl -k -g nft-homelab-drop    # dropped packets (rate limited)
sudo fail2ban-client status sshd          # banned IPs
sudo fail2ban-client set sshd unbanip <ip>
sudo systemctl restart homelab-firewall   # safe: never touches K3s rules
```

Common causes:
- Client network not in `homelab_lan_cidrs` → add it in
  `ansible/inventory/group_vars/all/main.yml` and run `make provision`.
- Service reachable on LAN but not over Tailscale → check the port is listed
  in `firewall_tcp_ports_tailnet`.
