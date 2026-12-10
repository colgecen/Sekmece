# Görev Listesi

Kural: sırayla, her seferinde **tek görev**. Kutu görevin commit'inde işaretlenir. Her satır: **ID · önerilen commit · Kabul**. Bağımlılık "← T-xxx". Süreç: `CLAUDE.md` §2, `docs/WORKFLOW.md`.

Gösterim: `[ ]` yapılmadı, `[x]` bitti. Tüm "Kabul"lar geçerli olmadan kutu işaretlenmez.

---

## Faz 0: Temel

- [x] **T-001** `build(core): create godot project with desktop settings`
  Kabul: `project.godot` var; pencere 1280x720, stretch `canvas_items`, aspect `keep`; render **Compatibility**; `Input.use_accumulated_input=false`; fizik motoru kullanılmıyor; `.godot-version` güncel kararlı 4.x'e sabitlenmiş (README'deki sürümle tutarlı); `.gitignore` `.godot/` içerir; proje editörde hatasız açılıyor, boş ana sahne çalışıyor.

- [x] **T-002** `build(deps): add gut test framework and gdtoolkit config` ← T-001
  Kabul: `addons/gut` (9.x) eklendi; `scripts/verify.sh quick` yeşil (en az 1 örnek test); **bilerek bozuk bir test ile çıkış kodunun ≠ 0 olduğu doğrulandı** (kanıt commit gövdesinde); `gdformat --check` ve `gdlint` temiz.

- [ ] **T-003** `ci: add github actions and git hooks` ← T-002
  Kabul: `scripts/install-hooks.sh` çalışır; kötü mesajlı commit (`update`) hook'ta reddedilir, iyi mesaj geçer (iki durumun çıktısı kanıtlandı); `ci.yml` push'ta yeşil; PR'da commit mesajı denetimi çalışıyor.

- [x] **T-004** `feat(core): add seeded pcg32 random generator` ← T-002
  Kabul: U-RNG-1, U-RNG-2 yeşil; `randf/randi` çekirdekte kullanılmıyor (lint kuralı ya da grep testi).

- [x] **T-005** `feat(config): load and validate balance.json` ← T-002
  Kabul: `Config` sınıfı `data/balance.json` okur, şema dışı/eksik/negatif değerde alan adıyla hata verir; U-CFG-1 yeşil; kodda oynanış sayısı sabiti yok.

- [ ] **T-006** `docs(core): record pinned tool versions` ← T-001..T-003
  Kabul: README "Hızlı başlangıç" gerçek sürümlerle (Godot, GUT, gdtoolkit) güncel; temiz klonda adımlar izlenince `verify.sh full` yeşil (başka makinede/CI'da kanıtlandı).

## Faz 1: Harita

- [x] **T-010** `feat(maze): generate maze with iterative backtracker` ← T-004, T-005
  Kabul: yığın tabanlı (özyinelemesiz), seed ile deterministik; U-MAZE-1, U-MAZE-3 yeşil.

- [x] **T-011** `feat(maze): remove interior walls while keeping connectivity` ← T-010
  Kabul: silinen/iç duvar oranı [0.20, 0.30]; hâlâ bağlantılı; dış çerçeve tam; U-MAZE-2, U-MAZE-4 yeşil.

- [x] **T-012** `feat(maze): merge walls into rectangles and build cell grid` ← T-011
  Kabul: eksen hizalı dikdörtgenler (kalınlık `grid.wall_thickness`), bitişik aynı doğrultudaki duvarlar birleşmiş, hücre → duvar indeks tablosu var; U-WALL-1 yeşil.

- [x] **T-013** `feat(maze): add seed codes and size presets` ← T-010
  Kabul: 8 karakter Crockford base32, gidiş-dönüş, geçersiz giriş reddi; boyut ön ayarları + özel (6x4 … 40x22) sınırları; U-SEED-1, U-MAZE-5 yeşil.

- [x] **T-014** `feat(game): draw maze and fit camera to screen` ← T-012
  Kabul: duvarlar tema renginde çizilir; 8x5'ten 40x22'ye ekrana sığar, oran bozulmaz; 1280x720 ve 1920x1080 ekran görüntüsü `docs/screenshots/` altında.

## Faz 2: Fizik çekirdeği

- [x] **T-020** `feat(physics): add swept circle vs aabb and sat obb helpers` ← T-012
  Kabul: U-GEO-1 (40 elle hesaplı durum), U-GEO-2 yeşil; yüz, köşe, teğet, içeride başlama kapsanır.

- [x] **T-021** `feat(physics): add bullet sweep with reflection and corner handling` ← T-020
  Kabul: S-BUL-1 (100 000 mermi, tünelleme yok), S-BUL-2, S-BUL-3, S-BUL-4, S-BUL-5, S-BUL-6 yeşil; `diag` sayacı 0.

- [x] **T-022** `feat(physics): add tank movement with wall collision and sliding` ← T-020
  Kabul: S-TNK-1, S-TNK-2, S-TNK-3 yeşil.

- [x] **T-023** `feat(physics): resolve tank to tank collisions` ← T-022
  Kabul: S-TNK-5 yeşil; sıkışma durumunda kimse duvara gömülmez.

- [x] **T-024** `feat(physics): add bullet vs tank hit with self-hit grace` ← T-021, T-022
  Kabul: S-HIT-1 (hareketli tank, yüksek hız), S-FIRE-4 yeşil.

- [x] **T-025** `feat(physics): add muzzle spawn ray and fire rules` ← T-024
  Kabul: S-FIRE-1, S-FIRE-2, S-FIRE-3 (duvar dibinde ateş), S-BUL-7 yeşil; 5 mermi / 0.25 sn / 10 sn `balance.json`'dan.

- [x] **T-026** `feat(core): add fixed step simulation driver with state hash` ← T-025
  Kabul: `Simulation.step`, olay kuyruğu, `state_hash()`; S-DET-1 (10 000 tick x 2), S-DET-2 (çizim hızı bağımsızlığı) yeşil.

- [x] **T-027** `test(physics): add performance benchmarks and budget gate` ← T-026
  Kabul: P-TICK-1 (8 tank + 200 mermi) **ort ≤ 1.5 ms, p99 ≤ 3 ms**. Geçmezse: ölçüm + seçenekler (SoA, GDExtension) raporlanıp dur (ARCHITECTURE R1). Sonuç `tests/perf/results.json`.

## Faz 3: Oynanabilir çekirdek

- [x] **T-030** `feat(input): add input frame and classic control mode` ← T-026
  Kabul: klasik mod sim'e bağlı; geri tuşu yüzü **döndürmez**; hız ve dönüş `balance.json`'dan; birim testi yeşil.

- [x] **T-031** `feat(input): add direction mode with instant and smooth turning` ← T-030
  Kabul: 8 yön eşlemesi, karşıt tuş iptali, anında modda aynı-tick dönüş+hareket, akıcı modda `cos` hız çarpanı, durunca yönü koruma; S-TNK-4 yeşil.

- [x] **T-032** `feat(input): add mouse mode with independent turret` ← T-031
  Kabul: kule `aim_angle`'a anında bakar, gövde hareket yönüne; mermi kule yönünden çıkar; "WASD + fare" ve "sağ tıkla git" çalışır; tek fare = tek oyuncu kuralı.

- [x] **T-033** `feat(game): drive simulation from the game loop with interpolation` ← T-026
  Kabul: `game_root.gd` accumulator + `alpha` interpolasyon; 60/144/240 Hz'de pürüzsüz (elle QA notu); S-DET-2 yeşil; odak kaybında duraklama.

- [x] **T-034** `feat(tank): draw procedural tank with colors and animations` ← T-033
  Kabul: `docs/TANKS.md` §1-4 tam; 12 renk; `tools/tank_preview.tscn` ekran görüntüsü; renk körü simülasyon notu; kare süresi bütçesi.

- [x] **T-035** `feat(bullet): draw bullets with trails and bounce sparks` ← T-033
  Kabul: TANKS §3; yüksek kontrast seçeneği; iz sekmede kırılır.

- [x] **T-036** `feat(game): add round flow with spawn, last-alive and draw` ← T-034, T-035
  Kabul: S-ROUND-1, S-ROUND-3 yeşil; son ölümde 1.0 sn ağır çekim sonra anında yeni tur, yükleme yok.

- [x] **T-037** `feat(game): add match flow with target rounds and scoring` ← T-036
  Kabul: S-ROUND-2 yeşil; 1-1000 tur; skor şeridi (HUD) basit sürüm.

- [x] **T-038** `feat(game): add debug overlay on f3` ← T-033
  Kabul: tick süresi, mermi sayısı, seed, FPS; kapalıyken maliyet sıfır.

- [ ] **T-039** `docs(tasks): record phase 3 playtest notes` ← T-037
  Kabul: elle oynayıp "his" notları (hız, sekme, dönüş) `docs/PLAYTEST.md`'ye yazıldı; gerekirse `balance.json` ince ayarı ayrı `fix(config)` commit'leriyle. Etiket **v0.1.0**.
  > SORU: elle oynama notları geliştiriciden bekleniyor (`docs/PLAYTEST.md` tablosu). `v0.1.0` etiketi onaydan sonra atılacak (yayın akışını tetikler).

## Faz 4: Girdi ve ayarlar

- [x] **T-040** `feat(input): add bindings model with defaults for four players` ← T-031
  Kabul: `CONTROLS.md` §3 varsayılanları; `physical_keycode`; mod başına ayrı atama saklanır.

- [x] **T-041** `feat(input): detect binding conflicts and support swapping` ← T-040
  Kabul: U-CTL-1 yeşil; sessiz üstüne yazma yok.

- [x] **T-042** `feat(input): add gamepad support with hotplug` ← T-040
  Kabul: Xbox/PlayStation düzeni, ölü bölge 0.25, takınca/çıkarınca olay, çıkarınca duraklama; 3 modda eşleme.

- [x] **T-043** `feat(config): persist settings with atomic write and recovery` ← T-005
  Kabul: U-SET-1 yeşil (gidiş-dönüş, bozuk dosya → varsayılan + `.bak`, sürüm göçü).

## Faz 5: Arayüz

- [x] **T-050** `feat(ui): add dark theme tokens and font` ← T-001
  Kabul: `UI.md` §2 belirteçleri tek yerde; Barlow Semi Condensed + OFL lisansı; Türkçe karakter ve `İ` görsel testi; AA kontrast betiği yeşil.

- [x] **T-051** `feat(i18n): add tr and en translations with automatic locale` ← T-050
  Kabul: U-I18N-1, U-I18N-2 yeşil; açılışta sistem dili; ayarda Otomatik/Türkçe/English; kod içinde gömülü metin yok.

- [x] **T-052** `feat(ui): add main menu with match statistics` ← T-050, T-051
  Kabul: `UI.md` §4.1; menü gamepad/klavye/fare ile; istatistik şeridi (maç/zafer/yenilgi).

- [x] **T-053** `feat(ui): add number dial component` ← T-050
  Kabul: U-DIAL-1 yeşil; `UI.md` §5; fare/klavye/gamepad.

- [x] **T-054** `feat(ui): add color picker with palette and custom color` ← T-050
  Kabul: 12 renk + özel (V ≥ 0.35 sıkıştırma); çakışma kuralı (ΔE < 12 otomatik değişim).

- [x] **T-055** `feat(ui): add match setup screen` ← T-052, T-053, T-054, T-013
  Kabul: `UI.md` §4.2; tur çarkı + 5/10/20; boyut; bot sayısı 0-7 (toplam ≤ 8); zorluk; kural seti; seed; oyuncular; canlı harita önizlemesi; ayarlar kaydediliyor.

- [x] **T-056** `feat(ui): add settings screen with rebinding` ← T-041, T-042, T-043, T-051
  Kabul: sekmeler (Kontroller/Ses/Görüntü/Erişilebilirlik/Dil/Gelişmiş Maç); `CONTROLS.md` §4 tüm akışlar; yeniden başlatınca kalıcı.

- [x] **T-057** `feat(ui): add in-game hud and pause menu` ← T-037, T-050
  Kabul: skor şeridi, Esc duraklatma (oyun gerçekten durur), TR/EN.

- [x] **T-058** `feat(ui): add match end overlay` ← T-037, T-057
  Kabul: `SPEC` §5 ve `UI` §4.5: ≤ 100 ms kararma, **bekleme yok**, sol sütun hep "Sen", ZAFER/YENİLGİ renkleri, sağ sütun azalan sıralı, 3 düğme.

- [x] **T-059** `feat(stats): persist match stats and show fun titles` ← T-058, T-043
  Kabul: U-STAT-1 yeşil; ana ekran sayaçları maç sonunda artar; unvan satırları.

## Faz 6: Silahlar

- [x] **T-060** `feat(weapons): add pickup crates` ← T-037
  Kabul: WEAPONS §1 kuralları; testler (mesafe, en çok 2, ömür); determinist.

- [x] **T-061** `feat(weapons): add laser with bounce preview` ← T-060
  Kabul: WEAPONS §2.1; S-WPN-laser yeşil.

- [x] **T-062** `feat(weapons): add frag bomb` ← T-060
  Kabul: §2.2; 16 parça, seker; S-WPN-frag.

- [x] **T-063** `feat(weapons): add gatling gun` ← T-060
  Kabul: §2.3; 24 mermi, sapma, yavaşlama; mermi sınırına dahil değil.

- [x] **T-064** `feat(weapons): add homing missile with flow field` ← T-060
  Kabul: §2.4; 200 haritada rakibe her zaman ulaşır; akış alanı tampon yeniden kullanır.

- [x] **T-065** `feat(weapons): add rc missile` ← T-060
  Kabul: §2.5; tank donar, yönlendirme, tekrar basınca patlama.

- [x] **T-066** `feat(weapons): add shield` ← T-060
  Kabul: §2.6; S-HIT-2 yeşil; görsel TANKS §4.

- [x] **T-067** `feat(config): add rule presets and weapon frequency setting` ← T-055, T-060
  Kabul: Klasik/Kaos/Sadece Mermi/Hızlı `SPEC` §6'ya uygun; Gelişmiş Maç ayarları.

## Faz 7: Botlar

- [x] **T-070** `feat(bots): add grid flow field pathfinding` ← T-012
  Kabul: BFS akış alanı, tampon yeniden kullanımı, her hücreye yol bulunur (200 harita).

- [x] **T-071** `feat(bots): add bullet tracer matching the core solver` ← T-021
  Kabul: 1000 rastgele atışta çekirdekle **birebir** aynı bitiş/sekme sayısı.

- [x] **T-072** `feat(bots): add bot controller with difficulty profiles` ← T-070, T-071
  Kabul: BOTS §1-2 (tehdit, saldırı, konumlanma); aynı `InputFrame` arayüzü; deterministik.

- [x] **T-073** `feat(bots): add bullet dodging` ← T-072
  Kabul: kaçınma ufku profile göre; Zor kendi mermisiyle ölme < %2.

- [x] **T-074** `feat(bots): add weapon usage` ← T-072, T-066
  Kabul: BOTS §2 adım 5; silahlar testte kullanılıyor.

- [x] **T-075** `test(bots): add bot tournament and stuck detector` ← T-073, T-074
  Kabul: 1000 tur çökme yok; Zor→Kolay ≥ %70, Normal→Kolay ≥ %55; takılı kalan bot yok; P-BOT-1 ≤ 1 ms.

## Faz 8: Tekrar ve antrenman

- [x] **T-080** `feat(replay): record inputs and play back deterministically` ← T-026
  Kabul: `.ttr` biçimi (ARCHITECTURE §5); S-DET-3 yeşil; son 3 tur saklanır.

- [x] **T-081** `feat(replay): add watch last round with slow motion` ← T-080, T-058
  Kabul: maç sonunda "Son Turu İzle"; normal/yavaş; uyumsuz sürüm uyarısı.

- [x] **T-082** `feat(game): add practice mode with bounce path preview` ← T-037
  Kabul: rakipsiz, ölümsüz; nişan yolu 3 sekmeye kadar çizilir (çekirdek çözücüyle, tahmin değil).

## Faz 9: His ve ses

- [x] **T-090** `feat(game): add smoke, debris, scorch marks and track trails` ← T-034
  Kabul: TANKS §5-6; kozmetik RNG ayrı (determinizm testi yeşil); 8 tank maliyeti bütçe içinde.

- [x] **T-091** `feat(game): add screen shake and slow motion with toggles` ← T-036
  Kabul: son ölümde 1.0 sn / 0.3x ve 0.25 sn sarsıntı; erişilebilirlik ayarları kapatır.

- [x] **T-092** `feat(audio): generate sound effects with a script` ← T-001
  Kabul: `tools/gen_sfx.py` (numpy/wave ile özgün efektler: atış, sekme, patlama, kutu alma, menü); orijinal oyundan hiçbir ses yok; `assets/audio/` + üretim betiği commit'li.

- [x] **T-093** `feat(audio): add audio bus and play events` ← T-092, T-033
  Kabul: Ana/Efekt veri yolları ve ayarlar; olay kuyruğundan tetikleme; sekme sesi aynı karede çok kez çalmaz (sınırlama).

## Faz 10: Cila ve yayın

- [x] **T-100** `feat(ui): add accessibility options` ← T-056
  Kabul: tank numaraları, desen işareti, sarsıntı/ağır çekim kapatma, yüksek kontrast mermi.

- [x] **T-101** `perf(core): profile and optimize hot paths` ← T-027
  Kabul: P-TICK-1/2, P-VIEW-1 bütçe içinde; 30 dk oyunda bellek büyümüyor (profil kanıtı).

- [ ] **T-102** `build(release): add windows export preset` ← T-001
  Kabul: `export_presets.cfg`; "Windows Desktop" preseti tek `.exe` (PCK gömülü); başka makinede çalışır. **R3 için erken dene.**
  > NOT: preset ve tek `.exe` hazır; gerçek Windows'ta çalıştığı doğrulanmadı.

- [x] **T-103** `build(release): add linux export and appimage script` ← T-102
  Kabul: `.x86_64` + `scripts/build-appimage.sh` → `.AppImage`; eski bir dağıtımda ve yeni birinde açılır.
  > NOT: Ubuntu 20.04 ve 24.04 container'larında başsız, Fedora masaüstünde pencereli açıldı.

- [ ] **T-104** `ci(release): add release workflow and changelog generation` ← T-102, T-103
  Kabul: etiket `vX.Y.Z` → artifact'lar GitHub Release'e; `cliff.toml`; `scripts/check-version.sh` etiket ile `project.godot` sürümünü karşılaştırır.
  > NOT: iş akışı, `cliff.toml` ve sürüm denetimi yazılı ve yerelde denendi; GitHub Actions (faturalama) hiç çalışmadığı için etiketle yayın doğrulanmadı.

- [ ] **T-105** `docs: complete manual qa checklist` ← hepsi
  Kabul: `TESTING.md` §4 listesi gerçek donanımda bitirildi, bulgular `docs/QA-LOG.md`'de; açık kritik hata yok.
  > NOT: günlük açıldı; elle ve gerçek donanımda denenecek maddeler geliştiriciyi bekliyor.

- [ ] **T-106** `docs: finalize readme, license and game name` ← T-105
  Kabul: özgün oyun adı, lisans (**Apache-2.0 seçildi**, `LICENSE` eklendi; burada yalnız README'nin tutarlılığı doğrulanır), ekran görüntüleri, README güncel; üçüncü taraf lisanslar listelendi (`THIRD_PARTY.md`).

---

## Geliştirici isteğiyle eklenenler

- [x] **T-107** `feat(ui): add a light theme and simplify the settings screen` ← T-056
  Kabul: Görüntü sekmesinde Koyu / Açık seçimi, anında uygulanır ve kalıcıdır; açık temada mermi siyah, metin kontrastı ≥ 4.5:1; ayarlar ekranında altı çizili sekmeler, tank renkli oyuncu seçici, başlıklı tuş tablosu, ortalanmış sütun.

- [x] **T-108** `feat(weapons): add the drill` ← T-107
  Kabul: kutudan çıkar; namlu ucundaki çubuk duvardan geçer, dönerken süpürür, en çok 1 rakip öldürür; kalkan korur; duvarda delik izi; botlar kullanır ve kaçar.

- [x] **T-109** `feat(weapons): drop crates near the trailing tank` ← T-108
  Kabul: kutu geride kalanın / iki kişi kalınca baskı altındakinin yakınında doğar; tekrar kaydı skorları taşır.

- [x] **T-110** `feat(game): show picked weapons in large coloured letters` ← T-108
  Kabul: büyük, silaha özel renkte, temaya göre kenarlı; mermisiz yanda; solarak kaybolur.

- [x] **T-111** `feat(input): make mouse mode the default for player one` ← T-056
  Kabul: ayar yapmadan WASD + sol tık; dokunulmamış eski ayar dosyası da taşınır; kol takılıyken fare çalışır.

- [x] **T-112** `feat(weapons): crates only every few rounds` ← T-109
  Kabul: kutulu eller 3-5 elde bir; Kaos ve Antrenman her el; tekrar kaydı bunu taşır.

- [x] **T-113** `chore(game): simplify the icon to the tank alone` ← T-106
  Kabul: yalnız tank, saydam zemin (çerçeve, arka plan, mermi ve izi yok); aynı poz ve renk; kırpılmadan en büyük boy.

- [x] **T-114** `feat(ui): add a branded splash screen` ← T-113
  Kabul: Godot logosu yok; simge, ad, kısa tanım; kısa sürer ve tuşla geçilir.

---

## Öneriler (yapılmaz, sorulur)

_(Ajan buraya `T-???` önerisi ekler. Geliştirici onaylayınca numaralanır.)_
