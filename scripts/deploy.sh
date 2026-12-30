#!/usr/bin/env bash
set -euo pipefail
: "${RESOURCE_GROUP:?Set RESOURCE_GROUP}"
: "${CONTAINER_APP:?Set CONTAINER_APP}"
: "${IMAGE:?Set IMAGE to the tested image digest}"
if [[ ! "$IMAGE" =~ ^ghcr\.io/[a-z0-9._/-]+@sha256:[0-9a-f]{64}$ ]]; then
  printf 'IMAGE must be a GHCR image pinned by SHA-256 digest.\n' >&2
  exit 1
fi

az containerapp update --resource-group "$RESOURCE_GROUP" --name "$CONTAINER_APP" \
  --image "$IMAGE" --output none
revision=$(az containerapp show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" \
  --query properties.latestRevisionName -o tsv)
url="https://$(az containerapp show -g "$RESOURCE_GROUP" -n "$CONTAINER_APP" \
  --query properties.configuration.ingress.fqdn -o tsv)"

for attempt in $(seq 1 60); do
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
