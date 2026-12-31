#!/usr/bin/env bash
# Checks that an image of the organisation escarcelle was built by its own publication.
#   bash verify-escarcelle.sh <app> [tag]     for example: bash verify-escarcelle.sh docker-radvd v1
# Needs the GitHub CLI logged in with "gh auth login", and Docker.
set -euo pipefail

# region: setup
app="${1:-docker-radvd}"
tag="${2:-dev}"
image="ghcr.io/escarcelle/${app}:${tag}"
# endregion: setup

# region: gh-attestation
gh attestation verify "oci://${image}" \
  --repo "escarcelle/${app}" \
  --signer-workflow escarcelle/ci/.github/workflows/publish.yaml
# endregion: gh-attestation
echo "Built by its own publication: $image"

# region: sbom
docker buildx imagetools inspect "$image" --format '{{ json .SBOM }}'
# endregion: sbom
