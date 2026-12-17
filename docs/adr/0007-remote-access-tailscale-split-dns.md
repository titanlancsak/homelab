# ADR 0007: Remote access with Tailscale split DNS and a /32 route

- **Status:** accepted
- **Date:** 2026-12

## Context
Services should work identically at home and away, without exposing anything
to the internet. Remote clients must resolve `*.lab.home.arpa` and reach Traefik.

## Options
1. Port-forward 443 on the router: exposes the apps publicly. Rejected.
2. Rewrite DNS to the laptop's Tailscale IP: breaks LAN-only devices (TVs,
   guests) that do not run Tailscale.
3. Advertise the whole LAN as a subnet route: conflicts with remote networks
   using the same private range and exposes every LAN device to the tailnet.
4. **Rewrite DNS to the LAN IP and advertise only that IP as a /32 route.**

## Decision
Option 4, with Tailscale split DNS forwarding `lab.home.arpa` to AdGuard Home
on the laptop's Tailscale address.

## Consequences
- ✅ One DNS answer works for LAN-only devices and for tailnet devices anywhere.
- ✅ Zero inbound ports on the router; access is governed by Tailscale ACLs.
- ✅ Minimal blast radius: only the laptop is reachable through the route.
- ❌ Two manual steps in the Tailscale admin console (route approval, split
  DNS). They could be codified with the Tailscale Terraform provider (roadmap).
