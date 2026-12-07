#!/usr/bin/env bash
# ci-local.sh tarafından konteynerde çalıştırılır: ci.yml'in "uses:" adımlarının karşılığını
# hazırlar, sonra "run:" adımlarını run_steps.py ile aynen çalıştırır.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
echo "== hazırlık (ubuntu paketleri)"
apt-get update -qq >/dev/null
apt-get install -qq -y git curl unzip ca-certificates python3 python3-venv python3-yaml \
  libfontconfig1 >/dev/null

echo "== checkout (tam geçmiş) $CI_SHA"
git config --global --add safe.directory '*'
git clone -q /src /work
cd /work
git checkout -q --detach "$CI_SHA"

echo "== python + gdtoolkit"
python3 -m venv /opt/venv
# shellcheck disable=SC1091
. /opt/venv/bin/activate
pip install -q "gdtoolkit==4.*" pyyaml
gdlint --version

version="$(tr -d '[:space:]' <.godot-version)"
echo "== godot $version (resmi sürüm, sha512 denetimli)"
base_url="https://github.com/godotengine/godot-builds/releases/download/${version}-stable"
name="Godot_v${version}-stable_linux.x86_64"
mkdir -p /cache
if [ ! -f "/cache/$name.zip" ]; then
  curl -fsSL -o "/cache/$name.zip" "$base_url/$name.zip"
fi
(cd /cache && curl -fsSL "$base_url/SHA512-SUMS.txt" | grep " $name.zip\$" | sha512sum -c -)
unzip -q -o "/cache/$name.zip" -d /opt/godot
ln -sf "/opt/godot/$name" /usr/local/bin/godot
godot --version

python3 scripts/ci/run_steps.py
