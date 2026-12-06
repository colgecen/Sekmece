---
name: release-export
description: Windows .exe ve Linux .AppImage dışa aktarma, sürüm etiketleme, changelog ve GitHub Release için kullan.
---

# Export ve Sürüm

## Gereksinimler

- Godot **dışa aktarma şablonları** editörle aynı sürümde (`.godot-version`).
- `export_presets.cfg` depoda. Preset adları sabit: `Windows Desktop`, `Linux`.
- Linux AppImage için `appimagetool`, simge `assets/icon.png` (256x256 en az).

## Komutlar

```bash
mkdir -p build
"$GODOT" --headless --path . --export-release "Windows Desktop" build/TankTrouble.exe
"$GODOT" --headless --path . --export-release "Linux"           build/TankTrouble.x86_64
scripts/build-appimage.sh build/TankTrouble.x86_64 build/TankTrouble.AppImage
```

- Windows: **PCK gömülü** tek `.exe` (`binary_format/embed_pck=true`), konsol penceresi kapalı.
- Linux: `.x86_64` ikilisi + AppImage. AppImage için `AppRun`, `.desktop`, simge `AppDir` içine konur (betik yapar).
- Render modu **Compatibility** (OpenGL). Vulkan şart değil.

## Sürümleme

1. `project.godot` içinde `application/config/version="X.Y.Z"` güncelle (`chore(release): bump version to X.Y.Z`).
2. `scripts/check-version.sh vX.Y.Z` ile etiket-sürüm uyumunu doğrula.
3. `git cliff --tag vX.Y.Z -o CHANGELOG.md` (Conventional Commits'ten). `docs(release): update changelog for vX.Y.Z`.
4. `git tag -a vX.Y.Z -m "vX.Y.Z"` ve `git push origin vX.Y.Z`.
5. `release.yml` derler, **Release**'e `.exe`, `.x86_64`, `.AppImage` ve sağlama (`sha256`) dosyalarını yükler.

## Doğrulama (yayından önce)

- [ ] Temiz bir Windows makinede `.exe` açılıyor (Godot kurulu olmayan)
- [ ] Eski ve yeni bir Linux dağıtımında `.AppImage` çift tıkla çalışıyor (`chmod +x` sonrası)
- [ ] Başlık çubuğu, simge, pencere boyutu, tam ekran (F11) doğru
- [ ] `user://` altında ayar/istatistik/replay dosyaları yazılıyor
- [ ] Sürüm numarası ana ekranda etiketle aynı
- [ ] `TESTING.md` §4 elle QA listesi tamam

## Dikkat

- Uygulama adı yayından önce **özgün** olmalı (README yasal not, R4).
- Üçüncü taraf lisanslar (`THIRD_PARTY.md`): Godot (MIT), GUT (MIT), Barlow (OFL). Lisans metinleri dağıtıma girer.
- İlk export'u erken dene (T-102/T-103), yayın haftasına bırakma (R3).
