#!/usr/bin/env bash
# Etiket ile project.godot sürümünün eşleştiğini doğrular.
# Kullanım: scripts/check-version.sh v1.2.3
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

tag="${1:?kullanım: check-version.sh vX.Y.Z}"
version="${tag#v}"

base="${version%%-*}"
if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-rc\.[0-9]+)?$ ]]; then
  echo "etiket vX.Y.Z biçiminde olmalı: $tag" >&2
  exit 1
fi

project_version="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot | head -n1)"
if [ "$project_version" != "$base" ]; then
  echo "sürüm uyuşmuyor: etiket=$version project.godot=${project_version:-yok}" >&2
  exit 1
fi
echo "sürüm tamam: $version"
