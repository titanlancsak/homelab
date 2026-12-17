#!/usr/bin/env bash
# Fails if any *.sops.yaml file passed as argument is not SOPS-encrypted.
set -euo pipefail
status=0
for f in "$@"; do
  if ! grep -q '^sops:' "$f"; then
    echo "ERROR: $f is not encrypted. Run: sops --encrypt --in-place $f"
    status=1
  fi
done
exit "${status}"
