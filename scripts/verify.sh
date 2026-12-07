#!/usr/bin/env bash
# Doğrulama kapısı. Kullanım: scripts/verify.sh [quick|full|bench|fuzz|docs|auto]
#   quick : veri doğrulama + gdformat + gdlint + tests/unit
#   full  : quick + godot import + tests/unit + tests/sim
#   bench : tests/perf (sonuç tests/perf/results.json)
#   fuzz  : tam ölçekli mermi fuzz'ı ve bot turnuvası (SIM_FULL=1; fizik ya da botlar değişince)
#   docs  : yalnız veri doğrulama (JSON/CSV)
#   auto  : değişen dosyalara göre docs ya da full seçer
# Ortam: GODOT (godot yolu, varsayılan "godot")
# Çıkış kodları: 0 başarılı, 1 doğrulama hatası, 2 eksik araç.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
MODE="${1:-full}"
GODOT="${GODOT:-godot}"

step() { printf '\n\033[1m== %s ==\033[0m\n' "$*"; }
fail() { printf 'verify: %s\n' "$*" >&2; exit 1; }
need() {
  command -v "$1" >/dev/null 2>&1 || {
    printf 'verify: gerekli komut yok: %s (%s)\n' "$1" "$2" >&2
    exit 2
  }
}

check_data() {
  step "veri dosyaları (JSON/CSV)"
  need python3 "JSON/CSV doğrulaması için"
  python3 -I - <<'PY'
import csv
import json
import pathlib
import sys

root = pathlib.Path(".")
errors = []

for path in sorted(root.glob("data/*.json")):
    try:
        json.loads(path.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        errors.append(f"{path}: geçersiz JSON: {exc}")

csv_path = root / "locale" / "translations.csv"
if csv_path.exists():
    with csv_path.open(encoding="utf-8", newline="") as handle:
        rows = list(csv.reader(handle))
    if not rows or rows[0] != ["keys", "en", "tr"]:
        errors.append(f"{csv_path}: başlık 'keys,en,tr' olmalı")
    seen = set()
    for number, row in enumerate(rows[1:], start=2):
        if len(row) != 3:
            errors.append(f"{csv_path}:{number}: 3 sütun olmalı, {len(row)} var")
            continue
        key, en, tr = row
        if not key or not en.strip() or not tr.strip():
            errors.append(f"{csv_path}:{number}: boş anahtar/çeviri ({key!r})")
        if key in seen:
            errors.append(f"{csv_path}:{number}: yinelenen anahtar {key!r}")
        seen.add(key)

if errors:
    print("\n".join(errors), file=sys.stderr)
    sys.exit(1)
print("veri dosyaları tamam")
PY
  if [ -f tools/check_contrast.py ]; then
    python3 -I tools/check_contrast.py >/dev/null || fail "tema kontrastı AA altında (tools/check_contrast.py)"
  fi
}

check_format_lint() {
  step "gdformat"
  need gdformat 'pip install "gdtoolkit==4.*"'
  local targets=()
  for dir in src tests tools; do
    [ -d "$dir" ] && targets+=("$dir")
  done
  if [ "${#targets[@]}" -gt 0 ] && find "${targets[@]}" -name '*.gd' -print -quit | grep -q .; then
    gdformat --check "${targets[@]}"
    step "gdlint"
    need gdlint 'pip install "gdtoolkit==4.*"'
    gdlint "${targets[@]}"
  else
    echo "gdscript dosyası yok, atlandı"
  fi
}

# project.godot çeviri dosyalarını listeler ama onları içe aktarmanın kendisi üretir: temiz
# kopyada ilk geçiş "dosya açılamadı" basar. O geçiş sessiz yapılır, asıl geçiş görünür kalır.
prime_import() {
  if [ ! -f locale/translations.en.translation ]; then
    "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
  fi
}

run_gut() {
  local dirs="$1"
  need "$GODOT" "Godot 4.x; GODOT ortam değişkeniyle yol ver"
  [ -f addons/gut/gut_cmdln.gd ] || fail "addons/gut yok (T-002)"

  # Yeni class_name eklenince küresel sınıf önbelleği eskir; testler sınıfı bulamaz.
  local cache=".godot/global_script_class_cache.cfg"
  prime_import
  if [ ! -f "$cache" ] || find src tests tools -name '*.gd' -newer "$cache" -print -quit 2>/dev/null | grep -q .; then
    "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
  fi

  local log status=0
  log="$(mktemp)"
  "$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd \
    -gdir="$dirs" -ginclude_subdirs -gexit 2>&1 | tee "$log" || status=$?

  # GUT, derlenmeyen bir test dosyasını sessizce atlar ve 0 ile çıkar (sahte yeşil).
  # Bu yüzden çıktıdaki motor/GUT hataları da başarısızlıktır.
  if grep -qE 'SCRIPT ERROR|Parse Error|Ignoring script|\[GUT ERROR\]' "$log"; then
    rm -f "$log"
    fail "test çıktısında betik/GUT hatası var (derlenmeyen test dosyası sessizce atlanmış olabilir)"
  fi
  rm -f "$log"
  [ "$status" -eq 0 ] || exit "$status"
}

# Tam ölçekli S-BUL-1, ayrı süreçlerde parça parça (GDScript iş parçacıkları hızlandırmıyor).
run_fuzz() {
  need "$GODOT" "Godot 4.x; GODOT ortam değişkeniyle yol ver"
  local shards="${SIM_SHARDS:-4}" i failed=0 dir
  local pids=()
  "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
  dir="$(mktemp -d)"
  for ((i = 0; i < shards; i++)); do
    SIM_FULL=1 SIM_SHARDS="$shards" SIM_SHARD="$i" "$GODOT" --headless --path . \
      -s addons/gut/gut_cmdln.gd -gtest=res://tests/sim/test_bullet_fuzz.gd -gexit \
      >"$dir/$i.log" 2>&1 &
    pids+=("$!")
  done
  for ((i = 0; i < shards; i++)); do
    wait "${pids[$i]}" || failed=1
    grep -E "mermi=|\[Failed\]" "$dir/$i.log" || true
    if grep -qE 'SCRIPT ERROR|Parse Error|Ignoring script|\[GUT ERROR\]' "$dir/$i.log" ||
      ! grep -q "All tests passed" "$dir/$i.log"; then
      failed=1
    fi
  done
  rm -rf "$dir"
  [ "$failed" -eq 0 ] || fail "fuzz başarısız"
}

# 1000 turluk bot turnuvası (BOTS §4); oranlar bütün turlardan hesaplandığı için tek süreç.
run_tournament() {
  local log
  log="$(mktemp)"
  SIM_FULL=1 "$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd \
    -gtest=res://tests/sim/test_bot_tournament.gd -gexit >"$log" 2>&1 || true
  grep -E "TURNUVA|\[Failed\]" "$log" || true
  if grep -qE 'SCRIPT ERROR|Parse Error|Ignoring script|\[GUT ERROR\]' "$log" ||
    ! grep -q "All tests passed" "$log"; then
    rm -f "$log"
    fail "bot turnuvası başarısız"
  fi
  rm -f "$log"
}

resolve_auto() {
  local base changed
  base="$(git merge-base HEAD '@{upstream}' 2>/dev/null || true)"
  if [ -z "$base" ]; then
    echo full
    return
  fi
  changed="$(
    git diff --name-only "$base"...HEAD
    git diff --name-only
    git diff --name-only --cached
  )"
  if printf '%s\n' "$changed" | grep -Eq '^(src/|tests/|addons/|scenes/|assets/|data/|locale/|tools/|project\.godot$|export_presets\.cfg$)'; then
    echo full
  else
    echo docs
  fi
}

if [ "$MODE" = "auto" ]; then
  MODE="$(resolve_auto)"
  echo "verify: auto -> $MODE"
fi

case "$MODE" in
  docs)
    check_data
    ;;
  quick)
    check_data
    check_format_lint
    step "unit testleri"
    run_gut "res://tests/unit"
    ;;
  full)
    check_data
    check_format_lint
    step "godot içe aktarma"
    need "$GODOT" "Godot 4.x; GODOT ortam değişkeniyle yol ver"
    prime_import
    "$GODOT" --headless --path . --import
    step "unit + sim testleri"
    run_gut "res://tests/unit,res://tests/sim"
    ;;
  fuzz)
    step "tam ölçekli sim fuzz testleri"
    run_fuzz
    step "1000 turluk bot turnuvası"
    run_tournament
    ;;
  bench)
    step "performans testleri"
    run_gut "res://tests/perf"
    ;;
  *)
    fail "bilinmeyen mod: $MODE (quick|full|bench|fuzz|docs|auto)"
    ;;
esac

printf '\n\033[1;32mverify %s: TAMAM\033[0m\n' "$MODE"
