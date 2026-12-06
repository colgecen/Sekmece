#!/usr/bin/env bash
# Conventional Commits denetimi. Kullanım: scripts/check-commit-msg.sh <mesaj-dosyası>
# Kabul: type(scope)[!]: açıklama   (başlık ≤ 72 karakter, küçük harf/rakam ile başlar, nokta ile bitmez)
# Çıkış: 0 geçerli, 1 geçersiz.
set -euo pipefail

file="${1:?kullanım: check-commit-msg.sh <mesaj-dosyası>}"

types='feat|fix|perf|refactor|test|docs|build|ci|chore|style|revert'
scopes='physics|maze|tank|bullet|weapons|bots|input|ui|i18n|stats|replay|audio|build|config|core|game|tasks|deps|release'

# yorum satırlarını at, ilk boş olmayan satır başlıktır
subject="$(grep -v '^#' "$file" | sed -n '/./{p;q}')"

if [ -z "$subject" ]; then
  echo "commit mesajı boş" >&2
  exit 1
fi

# otomatik üretilen mesajlar
case "$subject" in
  "Merge "* | "Revert \""* | "fixup! "* | "squash! "*) exit 0 ;;
esac

re='^('"$types"')(\(('"$scopes"')(,('"$scopes"'))*\))?!?: [a-z0-9`].*[^.]$'

if ! [[ "$subject" =~ $re ]]; then
  cat >&2 <<EOF
Geçersiz commit başlığı:
  $subject

Beklenen biçim:
  <type>(<scope>)[!]: <küçük harfle başlayan emir kipi özet>

  type  : ${types//|/ }
  scope : ${scopes//|/ }   (isteğe bağlı, birden çoksa virgülle)
  Kurallar: İngilizce, küçük harfle başla, sonda nokta yok.

Örnek:
  feat(physics): add swept bullet reflection at wall corners
EOF
  exit 1
fi

if [ "${#subject}" -gt 72 ]; then
  echo "başlık ${#subject} karakter, en çok 72 olmalı:" >&2
  echo "  $subject" >&2
  exit 1
fi

# başlıktan sonra gövde varsa araya boş satır konmalı
second="$(grep -v '^#' "$file" | sed -n '2p')"
if [ -n "$second" ]; then
  echo "başlık ile gövde arasında boş satır olmalı" >&2
  exit 1
fi

exit 0
