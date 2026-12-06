# TankTrouble: Ajan Çalışma Kuralları

Bu dosya, depoda çalışan her AI ajanının (Claude Code, vb.) **ilk okuyacağı** dosyadır. Buradaki kurallar tartışmaya açık değildir. Çelişki görürsen dur ve geliştiriciye sor.

**Proje:** Offline, masaüstü (Windows `.exe`, Linux `.AppImage`) çok oyunculu tank oyunu. TankTrouble tarzı: labirent, seken mermiler, tek vuruşta ölüm. Godot 4 + GDScript. Fizik motor fiziği değil, **kendi yazdığımız deterministik çekirdek**.

## 1. Okuma sırası

1. `docs/SPEC.md`: oyun ne yapar
2. `docs/ARCHITECTURE.md`: kod nasıl bölünür
3. `docs/PHYSICS.md`: fizik çekirdeğinin kesin kuralları
4. `docs/WORKFLOW.md`: commit, doğrulama, push
5. `TASKS.md`: sıradaki iş
6. İlgili göreve göre: `CONTROLS.md`, `UI.md`, `TANKS.md`, `WEAPONS.md`, `BOTS.md`, `TESTING.md`
7. `.claude/skills/*/SKILL.md`: ilgili beceri

Sayıların tek kaynağı `data/balance.json`. Belgelerdeki sayılar onunla çelişirse **json haklıdır**, belgeyi düzelt.

## 2. Çalışma döngüsü (her görev için, istisnasız)

1. `TASKS.md` içinden **sıradaki ilk işaretsiz görevi** al. Bağımlılıklarını kontrol et. Aynı anda tek görev.
2. Doğru dalda ol: faz başına bir dal, `phase/<n>-<ad>` (ör. `phase/2-physics`). Yoksa `main`'den aç.
3. Fizik ve mantık görevlerinde **önce test**, sonra kod. Test kırmızı olmadan koda başlama.
4. Kodu yaz. Görevin **Kabul** satırı bitişin tanımıdır, fazlasını da eksiğini de yapma.
5. `scripts/verify.sh quick` çalıştır. Kırmızıysa düzelt, commit'e geçme.
6. **Commit** at (Conventional Commits, bkz. §3). Tek mantıksal değişiklik, tek commit. `TASKS.md`'deki kutuyu aynı commit'te işaretle.
7. `scripts/verify.sh full` çalıştır (pre-push hook zaten yapar). Kırmızıysa düzeltme commit'i at (`fix(...)`), tekrar çalıştır.
8. **Push** et. Sonra CI sonucunu izle: `gh run watch`. Kırmızı CI = görev bitmedi.
9. Görev bitince geliştiriciye 3-5 satır rapor ver: ne yapıldı, hangi testler geçti, sıradaki görev. Günlük anlatma, kanıt göster (test çıktısı, sayılar).

Faz bitince `main`'e **PR** aç (şablon `.github/pull_request_template.md`), CI yeşilken **rebase merge** (commit geçmişi korunur, squash yok).

## 3. Commit kuralları (özet; ayrıntı `docs/WORKFLOW.md`)

Biçim: `<type>(<scope>): <küçük harfle emir kipi özet>`, en çok 72 karakter, sonda nokta yok, **İngilizce**.

- type: `feat fix perf refactor test docs build ci chore style revert`
- scope: `physics maze tank bullet weapons bots input ui i18n stats replay audio build config core game tasks deps release`
- Kırıcı değişiklik: `feat(config)!:` ve gövdede `BREAKING CHANGE: ...`
- Gövde (isteğe bağlı): boş satırdan sonra, neden-ne. Alt bilgi: `Refs: T-021`
- Örnek: `feat(physics): add swept bullet reflection at wall corners`
- `commit-msg` hook'u bunu zorlar. **`--no-verify` yasak.** Hook'u atlatmak için mesajı oynama.
- Her commit tek başına derlenir ve testleri geçer (bisect edilebilir). "WIP" commit'i yok.

## 4. Doğrulama kapıları

| Kapı | Ne zaman | Komut |
|---|---|---|
| quick | her commit öncesi | `scripts/verify.sh quick` (veri doğrulama, gdformat, gdlint, unit testler) |
| full | her push öncesi | `scripts/verify.sh full` (quick + import + sim testleri) |
| bench | fizik/bot değişince | `scripts/verify.sh bench` (performans, bilgi amaçlı ama bütçeyi aşarsan sebebini yaz) |
| CI | her push sonrası | GitHub Actions, yeşil olmadan görev bitmez |

Bir testi **geçsin diye gevşetme, silme, atlama.** Test yanlışsa neden yanlış olduğunu commit gövdesinde yaz.
Doğrulayamadığın bir şeyi (ör. Godot bu makinede yok) "çalışıyor" diye raporlama; "doğrulanmadı" yaz.

## 5. Kod kuralları

- GDScript, **statik tipli** (`var x: float`, dönüş tipleri zorunlu). `gdformat` + `gdlint` temiz.
- Katman kuralı: `src/core/` **Node içermez** (`RefCounted`/`Resource` sınıfları), sahne ağacını, `Input`'u, `Time`'ı, global `randf()`'i bilmez. Oyun mantığı burada, çizim `src/game` ve `src/ui`'da.
- Sihirli sayı yok. Oynanış sayıları `data/balance.json`'dan okunur.
- Tick içinde (`Simulation.step`) **bellek ayırma yok**: nesne havuzu kullan, dizileri yeniden kullan.
- Kullanıcıya görünen her metin `tr()` anahtarıdır (`locale/translations.csv`). Koda gömülü metin yok. Bkz. skill `i18n-tr-en`.
- Dosya adları `snake_case.gd`, sınıflar `PascalCase`, sabitler `UPPER_SNAKE`.
- Yorumlar "neden" anlatır, "ne"yi değil.

## 6. Fizik kuralları (değişmez)

1. Sabit adım **120 Hz**. Çizim ekran hızında, durumlar arası **interpolasyon**.
2. Çekirdek sayıları **64-bit `float`** alanlarla tutar. `Vector2` varsayılan Godot derlemesinde 32-bit'tir, çekirdekte kullanma.
3. Sekme, süpürmeli (swept) çarpışma ile yapılır: mermi duvarın içinden **asla** geçmez. Teğet/köşe durumları ayrı ele alınır.
4. Aynı tohum + aynı girdi = **birebir aynı sonuç** (determinizm). Çekirdekte global rastgelelik yok, `Pcg32` kullan.
5. Ayrıntılar `docs/PHYSICS.md`. Oradan sapmak için önce belgeyi güncelleyen ayrı bir `docs(physics)` commit'i at.

## 7. Yapma

- Orijinal TankTrouble'ın görsel, ses, isim veya kodunu kopyalama. Her şeyi kendimiz üretiriz.
- Online/LAN, hesap, mağaza, tank kozmetik satışı ekleme (bkz. SPEC §Kapsam dışı).
- Görev listesinde olmayan özellik ekleme. İyi bir fikrin varsa `TASKS.md` sonuna `T-???` önerisi olarak yaz, yapma.
- Yapay zeka klişesi arayüz yapma: `docs/UI.md` §Yasaklar listesi bağlayıcı.
- Gizli bilgi, token, kişisel yol commit'leme.
- Paylaşılan dala force-push etme.

## 8. Takılırsan

- Belirsiz gereksinim: varsayım yapma, `TASKS.md`'de ilgili görevin altına `> SORU:` yaz ve geliştiriciye sor.
- Kabul kriteri karşılanamıyorsa (ör. performans bütçesi): dur, ölçümü ve seçenekleri raporla. Bütçeyi sessizce değiştirme.
- Araç eksikse (Godot, gdtoolkit, GUT): neyin eksik olduğunu söyle, kurulum komutunu ver, geçici çözüm uydurma.

## 9. Beceriler (`.claude/skills/`)

| Skill | Ne zaman |
|---|---|
| `commit-and-push` | her commit/push döngüsünde |
| `physics-core` | `src/core` fizik koduna dokunurken |
| `godot-testing` | test yazarken/çalıştırırken |
| `ui-style` | herhangi bir arayüz işinde |
| `i18n-tr-en` | metin eklerken/değiştirirken |
| `tank-art` | tank/mermi/efekt çizimi |
| `release-export` | export, AppImage, sürüm |
