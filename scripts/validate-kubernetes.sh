#!/usr/bin/env bash
# Renders every kustomization under kubernetes/ and validates the output
# against Kubernetes and CRD JSON schemas (Flux, cert-manager, Traefik,
# Prometheus Operator) with kubeconform.
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "${REPO_ROOT}"

KUBECONFORM_FLAGS=(
  -strict
  -summary
  -ignore-missing-schemas
  -schema-location default
  -schema-location "https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json"
  -skip Secret
)

echo ">> Validating cluster entrypoint manifests"
find kubernetes/clusters -name '*.yaml' -not -path '*/flux-system/*' -print0 \
  | xargs -0 kubeconform "${KUBECONFORM_FLAGS[@]}"

find kubernetes -name kustomization.yaml -not -path '*/flux-system/*' -print0 | sort -z |
while IFS= read -r -d '' file; do
  dir=$(dirname "${file}")
  echo ">> kustomize build ${dir}"
  kustomize build "${dir}" | kubeconform "${KUBECONFORM_FLAGS[@]}"
done
