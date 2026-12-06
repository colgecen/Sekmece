#!/usr/bin/env bash
# Linux ikilisinden AppImage üretir.
# Kullanım: scripts/build-appimage.sh <girdi .x86_64> <çıktı .AppImage>
# Gerekenler: appimagetool (PATH'te), assets/icon.png (en az 256x256)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

bin="${1:?kullanım: build-appimage.sh <girdi.x86_64> <çıktı.AppImage>}"
out="${2:?kullanım: build-appimage.sh <girdi.x86_64> <çıktı.AppImage>}"
name="TankTrouble"   # yayın öncesi özgün oyun adıyla değiştir (README R4)

command -v appimagetool >/dev/null 2>&1 || { echo "appimagetool yok" >&2; exit 2; }
[ -f "$bin" ] || { echo "girdi yok: $bin" >&2; exit 1; }
[ -f assets/icon.png ] || { echo "assets/icon.png yok (T-103)" >&2; exit 1; }

appdir="$(mktemp -d)/${name}.AppDir"
mkdir -p "$appdir/usr/bin"

install -m 0755 "$bin" "$appdir/usr/bin/${name}"
# PCK gömülü değilse yanındaki .pck de kopyalanır
pck="${bin%.x86_64}.pck"
[ -f "$pck" ] && install -m 0644 "$pck" "$appdir/usr/bin/${name}.pck"

cp assets/icon.png "$appdir/${name}.png"

cat > "$appdir/AppRun" <<EOF
#!/bin/sh
HERE="\$(dirname "\$(readlink -f "\$0")")"
exec "\$HERE/usr/bin/${name}" "\$@"
EOF
chmod +x "$appdir/AppRun"

cat > "$appdir/${name}.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=${name}
Exec=${name}
Icon=${name}
Categories=Game;
EOF

mkdir -p "$(dirname "$out")"
ARCH=x86_64 appimagetool "$appdir" "$out"
chmod +x "$out"
echo "oluşturuldu: $out"
