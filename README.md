# Sekmece

Labirentte seken mermilerle tank savaşı. Tek vuruş öldürür, kendi mermin de dahil. İnternet gerektirmez; Linux (`.AppImage`) ve Windows (`.exe`) için tek dosya.

![Oyun içi](docs/screenshots/gameplay.png)

## Özellikler

- 1-4 yerel oyuncu, 7'ye kadar bot (üç zorluk), en çok 8 tank
- Klavye, fare ve oyun kolu; oyuncu başına klasik / yön / fare kontrolü, tuş atama
- Her turda yeni labirent; harita kodu ile aynı haritayı paylaşma
- Silahlar: lazer, parça bombası, makineli tüfek, güdümlü füze, uzaktan füze, kalkan, duvar delen matkap; kutular geride kalanın yanında çıkar
- Kural setleri: Klasik, Kaos, Sadece Mermi, Hızlı, Özel
- Antrenman modu (3 sekmelik nişan yolu), son turu tekrar izleme
- Erişilebilirlik: tank numaraları, renkten bağımsız desenler, yüksek kontrast mermi, sarsıntı ve ağır çekimi kapatma
- Türkçe ve İngilizce, koyu ve açık tema

![Maç ayarları](docs/screenshots/ui_setup_tr_1280x720.png)

![Açık tema](docs/screenshots/gameplay_light.png)

## Oynama

Henüz yayınlanmış bir sürüm yok; kaynaktan çalıştırın ya da derleyin.

```bash
godot --path .            # Godot 4.7.2 (sürüm .godot-version dosyasında)
```

| Oyuncu | İleri / geri / sol / sağ | Ateş |
|---|---|---|
| 1 | W S A D (ekran yönleri) + fare ile nişan | Sol tık |
| 2 | Ok tuşları | Sağ Shift |
| 3 | I K J L | O |
| 4 | Sayısal tuş takımı 8 5 4 6 | 0 |

1. oyuncu hiç ayar yapmadan fareyle oynar; klavyeyle ateş isteyen Klasik moda (W S A D, Q) geçebilir. Oyun kolunda A ya da sağ tetik ateş eder. `Esc` duraklatır, `F11` tam ekran, `F3` tanı bilgisi. Tuşlar Ayarlar > Kontroller'den değiştirilebilir.

## Derleme

Godot dışa aktarma şablonları (4.7.2) kurulu olmalı.

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Linux" build/Sekmece.x86_64
godot --headless --path . --export-release "Windows Desktop" build/Sekmece.exe
scripts/build-appimage.sh build/Sekmece.x86_64 build/Sekmece.AppImage   # appimagetool gerekir
```

`.AppImage` glibc 2.28 ve üstü ister (Ubuntu 20.04, Debian 10 ve sonrası).

## Geliştirme

Gerekenler: Godot 4.7.2, Python 3.10+, `pip install "gdtoolkit==4.*"`. GUT depoda (`addons/gut`).

```bash
scripts/install-hooks.sh        # commit-msg, pre-commit, pre-push kancaları
scripts/verify.sh full          # biçim, lint, tüm testler
scripts/verify.sh bench         # performans ölçümleri
scripts/verify.sh fuzz          # büyük mermi fuzz'ı ve bot turnuvası
scripts/ci-local.sh HEAD        # CI akışını temiz bir container'da koşar (podman)
godot --headless --audio-driver Dummy --path . -s tools/soak.gd -- 30   # uzun oyun / bellek testi
```

```
src/core/    saf mantık: fizik, harita, rastgele, silahlar (Node yok)
src/bots/    bot yapay zekâsı
src/game/    oyun sahnesi, görünümler, girdi, ayarlar
src/ui/      menüler, bileşenler, tema
tests/       unit/ sim/ perf/
data/        balance.json (tüm oynanış sayıları)
locale/      translations.csv (tr, en)
tools/       ses ve simge üreticileri, ekran görüntüsü araçları
```

| Belge | İçerik |
|---|---|
| `docs/SPEC.md` | Ürün şartnamesi |
| `docs/PHYSICS.md` | Fizik çekirdeği |
| `docs/CONTROLS.md`, `docs/UI.md`, `docs/TANKS.md` | Kontroller, arayüz, görseller |
| `docs/WEAPONS.md`, `docs/BOTS.md` | Silahlar ve botlar |
| `docs/ARCHITECTURE.md` | Mimari ve kararlar |
| `docs/TESTING.md`, `docs/QA-LOG.md` | Test kataloğu, elle denetim |
| `TASKS.md`, `CLAUDE.md`, `docs/WORKFLOW.md` | Görevler ve çalışma kuralları |

## Lisans

Kod **Apache License 2.0** (`LICENSE`). Tank, labirent, ses ve simge dahil bütün görsel ve işitsel varlıklar bu projeye özgüdür. Üçüncü taraf bileşenler ve lisansları: [`THIRD_PARTY.md`](THIRD_PARTY.md).
