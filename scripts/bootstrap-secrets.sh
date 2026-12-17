#!/usr/bin/env bash
# Generates every secret the homelab needs, encrypted with SOPS/age.
# Idempotent: existing files are never overwritten.
#
#   1. Creates an age key pair (if missing) and writes its public key to .sops.yaml
#   2. Creates SOPS-encrypted Kubernetes Secrets in kubernetes/secrets/laptop/
#   3. Creates the encrypted Ansible secrets file (restic password, Tailscale key)
#
# Back up the age private key! Without it the encrypted files are unreadable.
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
AGE_KEY_FILE=${SOPS_AGE_KEY_FILE:-${HOME}/.config/sops/age/keys.txt}
K8S_SECRETS_DIR="${REPO_ROOT}/kubernetes/secrets/laptop"
ANSIBLE_SECRETS="${REPO_ROOT}/ansible/inventory/group_vars/all/secrets.sops.yaml"

for bin in age-keygen sops openssl; do
  command -v "${bin}" >/dev/null || { echo "Missing dependency: ${bin} (sudo pacman -S age sops openssl)"; exit 1; }
done

random() { openssl rand -base64 48 | tr -d '/+=\n' | cut -c1-"${1:-32}"; }

# --- 1. age key -------------------------------------------------------------
if [[ ! -f ${AGE_KEY_FILE} ]]; then
  echo ">> Generating age key at ${AGE_KEY_FILE}"
  mkdir -p "$(dirname "${AGE_KEY_FILE}")"
  age-keygen -o "${AGE_KEY_FILE}" 2>/dev/null
  chmod 600 "${AGE_KEY_FILE}"
fi
AGE_PUBLIC_KEY=$(age-keygen -y "${AGE_KEY_FILE}")
sed -i -E "s/age1[a-z0-9]+/${AGE_PUBLIC_KEY}/g" "${REPO_ROOT}/.sops.yaml"
echo ">> .sops.yaml now encrypts to ${AGE_PUBLIC_KEY}"
export SOPS_AGE_KEY_FILE=${AGE_KEY_FILE}

cd "${REPO_ROOT}"

# --- 2. Kubernetes secrets --------------------------------------------------
new_k8s_secret() { # file namespace name key=value...
  local file="${K8S_SECRETS_DIR}/$1" namespace=$2 name=$3
  shift 3
  if [[ -f ${file} ]]; then
    echo "   = ${file#"${REPO_ROOT}"/} exists, skipping"
    return
  fi
  {
    echo "apiVersion: v1"
    echo "kind: Secret"
    echo "metadata:"
    echo "  name: ${name}"
    echo "  namespace: ${namespace}"
    echo "type: Opaque"
    echo "stringData:"
    for kv in "$@"; do echo "  ${kv%%=*}: \"${kv#*=}\""; done
  } > "${file}"
  sops --encrypt --in-place "${file}"
  echo "   + ${file#"${REPO_ROOT}"/}"
}

echo ">> Kubernetes secrets"
GRAFANA_PASSWORD=$(random 24)
new_k8s_secret grafana-admin.sops.yaml monitoring grafana-admin \
  "admin-user=admin" "admin-password=${GRAFANA_PASSWORD}"
new_k8s_secret vaultwarden-admin.sops.yaml vaultwarden vaultwarden-admin \
  "ADMIN_TOKEN=$(random 48)"

# Regenerate the kustomization from the files present.
{
  echo "# Managed by scripts/bootstrap-secrets.sh: lists the SOPS-encrypted Secrets"
  echo "# in this directory. Flux decrypts them with the sops-age key."
  echo "apiVersion: kustomize.config.k8s.io/v1beta1"
  echo "kind: Kustomization"
  echo "resources:"
  for f in "${K8S_SECRETS_DIR}"/*.sops.yaml; do echo "  - $(basename "${f}")"; done
} > "${K8S_SECRETS_DIR}/kustomization.yaml"

# --- 3. Ansible secrets -----------------------------------------------------
echo ">> Ansible secrets"
if [[ -f ${ANSIBLE_SECRETS} ]]; then
  echo "   = ${ANSIBLE_SECRETS#"${REPO_ROOT}"/} exists, skipping"
else
  read -rp "   Tailscale auth key (Enter to skip and log in interactively later): " TS_KEY
  RESTIC_PASSWORD=$(random 40)
  cat > "${ANSIBLE_SECRETS}" <<YAML
restic_password: "${RESTIC_PASSWORD}"
restic_s3_access_key_id: ""
restic_s3_secret_access_key: ""
tailscale_authkey: "${TS_KEY}"
YAML
  sops --encrypt --in-place "${ANSIBLE_SECRETS}"
  echo "   + ${ANSIBLE_SECRETS#"${REPO_ROOT}"/}"
  echo
  echo "   !! Restic password (save it in your password manager NOW):"
  echo "      ${RESTIC_PASSWORD}"
fi

if [[ -n ${GRAFANA_PASSWORD:-} ]] && grep -q grafana-admin "${K8S_SECRETS_DIR}/kustomization.yaml"; then
  echo
  echo ">> Grafana login: admin / read it any time with:"
  echo "   sops -d kubernetes/secrets/laptop/grafana-admin.sops.yaml | grep admin-password"
fi

cat <<MSG

Done. Next steps:
  1. Back up ${AGE_KEY_FILE} somewhere safe (password manager / USB stick).
  2. git add .sops.yaml kubernetes/secrets ansible/inventory/group_vars/all/secrets.sops.yaml
  3. git commit -m "chore: add encrypted secrets" && git push
MSG
