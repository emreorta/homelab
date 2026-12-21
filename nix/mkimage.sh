#!/usr/bin/env bash
# Build a guest's Incus image from this flake and import it:
#   ./mkimage.sh <guest> [remote]
# [remote] is an Incus remote (added with `incus remote add`); without it
# the image imports into the local Incus.
set -euo pipefail

cd "$(dirname "$0")"

guest="${1:?usage: mkimage.sh <guest> [remote]}"
remote="${2:-}"

nix build ".#nixosConfigurations.${guest}.config.system.build.repartImage" \
  --out-link "result-${guest}"
nix build ".#nixosConfigurations.${guest}.config.system.build.metadata" \
  --out-link "result-${guest}-metadata"

target=""
[[ -n "$remote" ]] && target="${remote}:"

incus image import \
  "result-${guest}-metadata"/tarball/*.tar.xz \
  "result-${guest}"/nixos.qcow2 \
  "${target}" \
  --alias "nixos/${guest}"
