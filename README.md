# TankTrouble

Offline masaüstü tank oyunu: labirent, seken mermiler, tek vuruşta ölüm. 1-4 yerel oyuncu, botlar, gamepad, Türkçe/İngilizce, karanlık tema. Windows (`.exe`) ve Linux (`.AppImage`).

> **Yasal not:** "TankTrouble" bu depo için çalışma adıdır. Orijinal oyunun adı, görselleri ve sesleri başkasına aittir. Bu projede hiçbiri kullanılmaz, her varlık özgündür. Yayına çıkmadan önce oyuna **farklı bir ad** ver (bkz. `docs/ARCHITECTURE.md` R4).

## Hızlı başlangıç

Gerekenler:

- Godot **4.7.x** (sürüm `.godot-version` dosyasında, T-001'de doğrulanıp sabitlenir)
- Python 3.10+ ve `pip install "gdtoolkit==4.*"` (`gdformat`, `gdlint`)
- GUT 9.x (test çerçevesi, T-002'de `addons/gut` altına eklenir)
- `git`, `gh` (GitHub CLI)

```bash
git clone git@github.com:<kullanici>/TankTrouble.git
cd TankTrouble
scripts/install-hooks.sh        # commit-msg, pre-commit, pre-push hook'ları
export GODOT=/yol/godot         # PATH'te "godot" yoksa
scripts/verify.sh full          # her şey yeşil olmalı
```

## Belgeler

| Dosya | İçerik |
|---|---|
| `CLAUDE.md` | AI ajanı için çalışma kuralları |
| `TASKS.md` | Sıralı görev listesi (T-001 …) |
| `docs/SPEC.md` | Ürün şartnamesi |
| `docs/PHYSICS.md` | Fizik çekirdeği |
| `docs/CONTROLS.md` | Kontrol modları, tuş atama |
| `docs/UI.md` | Arayüz tasarımı ve yasaklar |
| `docs/TANKS.md` | Tank ve mermi görsel tasarımı |
| `docs/WEAPONS.md`, `docs/BOTS.md` | Silahlar ve yapay zeka |
| `docs/ARCHITECTURE.md` | Mimari, riskler, kararlar |
| `docs/TESTING.md` | Test kataloğu, elle QA listesi |
| `docs/WORKFLOW.md` | Commit, doğrulama, push, sürüm |

## Klasörler

```
src/core/    saf mantık: fizik, harita, rastgele, ayar şemaları (Node yok)
src/game/    sahne, tank/mermi görünümü, tur/maç akışı
src/ui/      menüler, bileşenler, tema
src/bots/    bot yapay zekası
tests/       unit/ sim/ perf/
data/        balance.json (tüm oynanış sayıları)
locale/      translations.csv (tr, en)
scripts/     verify.sh, hook'lar, AppImage betiği
tools/       geliştirme araçları (ses üretici, tank önizleme)
```

## Lisans

Proje kodu **Apache License 2.0** altındadır, metin `LICENSE` dosyasındadır. Üçüncü taraf bileşenler (GUT, yazı tipi) kendi lisanslarıyla `assets/` ve `addons/` altında tutulur, liste T-106'da `THIRD_PARTY.md` olarak çıkar.
