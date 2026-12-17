# ADR 0003: Private CA and the home.arpa domain

- **Status:** accepted
- **Date:** 2026-12

## Context
Services need HTTPS (Vaultwarden's web vault refuses to work without a secure
context). Let's Encrypt needs either a public domain and open port 80, or a
DNS provider API for DNS-01.

## Decision
- Use `lab.home.arpa` as the base domain. RFC 8375 reserves `home.arpa` for
  home networks, so it can never clash with a real domain.
- cert-manager creates a **self-signed root CA** and issues a wildcard
  certificate from it, set as Traefik's default certificate.
- A Let's Encrypt DNS-01 issuer is documented as an opt-in
  (`docs/examples/letsencrypt-cloudflare.yaml`).

## Consequences
- ✅ Works fully offline, with no domain purchase and no inbound ports.
- ✅ Every new Ingress gets trusted TLS with zero per-app configuration.
- ❌ The root CA must be imported once on each client device.
