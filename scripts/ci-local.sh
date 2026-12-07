#!/usr/bin/env bash
# .github/workflows/ci.yml'i temiz bir Ubuntu konteynerinde çalıştırır (GitHub Actions yokken).
# Kullanım: scripts/ci-local.sh [git-ref]      (varsayılan HEAD; yalnız commit'lenmiş hal sınanır)
# Ortam:    CI_BASE  commit mesajı denetiminin başlangıcı (varsayılan: ilk commit, yani tüm geçmiş)
# Gerekli:  podman (ya da CI_ENGINE=docker)
set -euo pipefail
repo="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
engine="${CI_ENGINE:-podman}"
command -v "$engine" >/dev/null || { echo "ci-local: $engine bulunamadı" >&2; exit 2; }
sha="$(git -C "$repo" rev-parse "${1:-HEAD}")"
base="${CI_BASE:-$(git -C "$repo" rev-list --max-parents=0 "$sha" | tail -1)}"

# label=disable: depo salt okunur bağlanır, SELinux etiketleri değiştirilmez.
"$engine" run --rm --security-opt label=disable \
  -v "$repo:/src:ro" -v tanktrouble-ci-cache:/cache \
  -e CI_SHA="$sha" -e CI_BASE="$base" \
  docker.io/library/ubuntu:24.04 bash /src/scripts/ci/in-container.sh
