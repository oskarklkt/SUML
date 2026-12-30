#!/usr/bin/env bash
set -euo pipefail
: "${RESOURCE_GROUP:?Set RESOURCE_GROUP}"
: "${CONTAINER_APP:?Set CONTAINER_APP}"
: "${IMAGE:?Set IMAGE to the tested image digest}"
if [[ ! "$IMAGE" =~ ^ghcr\.io/[a-z0-9._/-]+@sha256:[0-9a-f]{64}$ ]]; then
  printf 'IMAGE must be a GHCR image pinned by SHA-256 digest.\n' >&2
  exit 1
fi

# Patch the raw template so Azure CLI model conversion cannot drop probes or scaling.
resource_id=$(az containerapp show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" --query id -o tsv)
resource_url="https://management.azure.com${resource_id}?api-version=2025-07-01"
payload=$(mktemp)
trap 'rm -f "$payload"' EXIT
az rest --method get --url "$resource_url" --query properties.template -o json > "$payload"
python3 - "$payload" "$IMAGE" <<'PYTHON'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
template = json.loads(path.read_text())
containers = template["containers"]
if len(containers) != 1 or containers[0]["name"] != "streamlit":
    raise SystemExit("Expected exactly one streamlit container; refusing to change another app.")
containers[0]["image"] = sys.argv[2]
template.pop("revisionSuffix", None)
path.write_text(json.dumps({"properties": {"template": template}}))
PYTHON
az rest --method patch --url "$resource_url" --body "@$payload" -o none
url="https://$(az containerapp show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" \
  --query properties.configuration.ingress.fqdn -o tsv)"

for attempt in $(seq 1 60); do
  revision=$(az containerapp show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" \
    --query properties.latestRevisionName -o tsv)
  ready=$(az containerapp revision show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" \
    --revision "$revision" \
    --query "properties.healthState == 'Healthy' && properties.provisioningState == 'Provisioned' && properties.active && properties.template.containers[0].image == '$IMAGE'" \
    -o tsv)
  if [[ "$ready" == "true" ]]; then
    curl --fail --silent --show-error --retry 12 --retry-all-errors \
      --retry-delay 5 --connect-timeout 10 --max-time 30 "$url/_stcore/health"
    printf '\nApplication: %s\nRevision: %s\nImage: %s\n' "$url" "$revision" "$IMAGE"
    if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
      printf 'Application: %s\n\nRevision: `%s`\n\nImage: `%s`\n' \
        "$url" "$revision" "$IMAGE" >> "$GITHUB_STEP_SUMMARY"
    fi
    exit 0
  fi
  sleep 5
done
az containerapp revision list -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" -o table
printf 'Revision %s did not become ready.\n' "$revision" >&2
exit 1
