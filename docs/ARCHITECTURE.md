# Mimari

## 1. Katmanlar

```
┌───────────────────────────────────────────────────────────┐
│ src/ui/        menüler, bileşenler, tema, i18n bağlama    │  Node'lu
│ src/game/      sahne, görünümler, input_router, akış      │  Node'lu
├───────────────────────────────────────────────────────────┤
│ src/bots/      bot denetleyicisi, BulletTracer            │  saf (RefCounted)
│ src/core/      Simulation, Maze, Pcg32, geometri, ayar    │  saf (RefCounted)
└───────────────────────────────────────────────────────────┘
        yukarıdaki katman aşağıdakini bilir, tersi asla
```

- `core` ve `bots` Godot sahne ağacına, `Input`, `Time`, `OS`, global rastgeleliğe **bağımlı değildir**. Bu sayede testlerde başsız (headless) çalışır, hızlıdır, gerekirse GDExtension'a taşınabilir.
- `game` ve `ui` çekirdeği çağırır, çekirdeğin ürettiği **olay kuyruğunu** (ölüm, sekme, atış, kutu alma) tüketir.

## 2. Klasör yapısı

```
src/core/
  pcg32.gd              rastgele sayı üreteci (tohumlu)
  config.gd             balance.json yükleme + doğrulama
  maze.gd               üretim (yığın tabanlı backtracker), duvar silme, bağlantı
  maze_walls.gd         duvarları birleştirip dikdörtgen listesi + hücre ızgarası
  seed_code.gd          8 karakter base32 <-> sayı
  maze_size.gd          boyut ön ayarları, özel boyut sınırları
  geom.gd               sweep_circle_aabb (r=0: ışın), overlap_obb_aabb, overlap_obb_obb
  simulation.gd         tick döngüsü, durum, state_hash
  fixed_stepper.gd      kare süresi -> sabit adım sayısı, alpha
  tank_state.gd         tank durumu (havuzlu)
  tank_physics.gd       tank hareketi, tank-duvar çözümü
  bullet_pool.gd        mermi havuzu (struct-of-arrays), sekme ve isabet
  gun.gd                ateş kuralları, namlu doğuşu
  weapons/              weapon.gd (türler), weapon_system.gd, laser.gd, specials.gd (bomba/füzeler)
  pickups.gd            silah kutuları
  match_rules.gd        kural setlerini temel ayarın üstüne uygular
  replay.gd             tur kaydı: biçim, yazma, okuma
  flow_field.gd         hücre ızgarasında BFS yol alanı (füze, botlar, sağ tıkla git)
  round_state.gd        tur bitiş kuralı
  match_state.gd        hedef tur sayısı, skor
  spawner.gd            tur başı yerleşimi
  input_frame.gd        girdi yapısı
  event_queue.gd        olay türleri ve kuyruk
src/bots/
  bot_squad.gd          turun botları, paylaşılan yol alanları
  bot_controller.gd     tek botun kararları
  shot_finder.gd        "bu açıyla ateş edersem ne olur"
  bullet_forecast.gd, dodger.gd   mermi yolu tahmini ve kaçınma
  bullet_tracer.gd, profiles.gd
src/game/
  game_root.gd          sabit adım sürücüsü (accumulator), sahne yönetimi
  input_router.gd       klavye/fare/gamepad -> InputFrame
  binding.gd, binding_editor.gd, player_controls.gd, pad_sticks.gd, settings.gd
  tank_view.gd, bullets_view.gd, arsenal_view.gd, maze_view.gd, board_view.gd
  effects.gd (namlu dumanı), wreckage.gd (parçalanma, yanık izi), track_view.gd (palet izi), screen_shake.gd
  sfx.gd                olay seslerini karede bir kez çalar; "Effects" veri yolu
  aim_path.gd           antrenman nişan yolu
  replay_store.gd, replay_player.gd   (kayıt biçimi çekirdekte: core/replay.gd)
src/ui/
  theme/tokens.gd, theme.tres
  components/number_dial.gd, color_picker.gd, segmented.gd, ...
  app.gd/.tscn (ana sahne), ui_screen.gd
  screens/main_menu, match_setup, settings_screen, hud, match_end, replay_viewer (kodla kurulur)
  i18n.gd               dil seçimi
tests/unit  tests/sim  tests/perf
data/balance.json       tüm oynanış sayıları
locale/translations.csv tr, en
```

## 3. Ana döngü

`game_root.gd`:

```gdscript
func _process(delta: float) -> void:
    _acc += minf(delta * _time_scale, MAX_STEPS * DT)
    while _acc >= DT:
        var frames := _input_router.sample()          # tick başına girdi
        _recorder.record(frames)
        _sim.step(frames)
        _dispatch(_sim.drain_events())                # ses, efekt, UI
        _acc -= DT
    _alpha = _acc / DT
    _views.update(_sim, _alpha)                       # interpolasyonlu görünüm
```

- `physics_ticks_per_second` Godot motor fiziği için kullanılmaz (motor fiziği hiç kullanılmıyor), 120'ye ayarlı kalabilir ama sürücü `_process`'tir.
- Pencere odak kaybı: duraklat. Kare süresi çok büyükse (`> 0.25 sn`) `acc` sınırlanır (zıplama yok).

## 4. Durum ve veri biçimleri

| Dosya | Yer | İçerik |
|---|---|---|
| `settings.json` | `user://` | sürüm, dil, ses, görüntü, erişilebilirlik, kontroller, son maç ayarları |
| `stats.json` | `user://` | `matches`, `wins`, `losses`, ek sayaçlar (sürüm numaralı) |
| `replays/*.ttr` | `user://` | son 3 tur: sürüm, seed, ayarlar, oyuncu/bot tanımı, tick başına girdi (sıkıştırılmış) |

- Yazma **atomik**: önce `.tmp`'ye yaz, sonra yeniden adlandır. Okuma hatasında dosya `.bak`'a taşınır ve varsayılanla devam edilir (oyun asla açılmama durumuna düşmez).
- Her dosyada `version` alanı, yükseltme için `migrate(version)` zinciri.

## 5. Replay biçimi (`.ttr`)

```
magic "TTR3" | sağlama (FNV-1a, kalanın tamamı)
build_version | seed(u64) | harita genişlik, yükseklik | kural seti + özel değerler | config_hash
tank_count | tank başına renk, bot zorluğu ("" = insan) ve tur başındaki skor (u32)
silah kutulu el mi (u8) | tick_count (u32) | state_hash (doğrulama) | girdi uzunluğu | zstd ile sıkıştırılmış girdiler
```

Girdi, tick başına tank başına: 1 bayt hareket (`move_x`, `move_y`, `turn`, `thrust`), 1 bayt bayrak (ateş, ateş basışı, iptal, nişan var, anında dönüş), nişan varsa u16.

Oyun turu `Replay.create_simulation` ile kurar, kayıt da oynatma da aynı yoldan geçer. Oynatma: aynı sürüm ve aynı denge sayıları (`config_hash`) değilse "uyumsuz kayıt" uyarısı; oynatılan turun son `state_hash`'i eşleşmezse yine uyarı. Botlar oynatmada çalışmaz, girdileri kayıttadır.

## 6. i18n

- `locale/translations.csv` (`keys,en,tr`). Godot CSV içe aktarıcısı `.translation` dosyalarını üretir.
- Açılışta: `OS.get_locale_language()` → `"tr"` ise `tr`, değilse `en`. Kullanıcı ayarı (`auto`/`tr`/`en`) bunu geçersiz kılar.
- Kod `tr("menu.play")` kullanır. Sayılar/tarih biçimi: Türkçe virgül ondalık, bu oyunda sayı biçimlendirme sade (tam sayılar).

## 7. Risk kaydı

| ID | Risk | Etki | Önlem |
|---|---|---|---|
| **R1** | GDScript fizik performansı yetmez (200+ mermi) | akıcılık hedefi | T-027 benchmark kapısı: 8 tank + 200 mermi tick ≤ 1.5 ms. Geçmezse `src/core` GDExtension'a (C++ godot-cpp) taşınır; API dar tutulur, testler aynen kalır |
| **R2** | Float farkları cihazlar arası replay'i bozar | replay uyumu | Replay yalnız aynı derleme sürümünde garanti, sürüm kontrolü + hash; online yok, risk düşük |
| **R3** | Export/CI (şablonlar, AppImage) ilk seferde sorun çıkarır | yayın gecikmesi | Faz 10'dan önce T-102/T-103'ü erken dene (boş sahneyle), sorun faz sonunda patlamasın |
| **R4** | **İsim/marka:** "TankTrouble" başkasının markası | yayın/yasal | Çözüldü: oyunun adı **Sekmece** (T-106) |
| **R5** | Gamepad/klavye farkları (Linux/Windows, Q-klavye vs AZERTY) | kontrol hataları | `physical_keycode` kullan, gerçek cihazda elle QA |
| **R6** | Anti-aliasing Compatibility modda tutarsız | görsel kalite | T-034'te ölç, gerekirse kontur tabanlı yumuşatma |
| **R7** | Yön modunda anında dönüş ince koridorda tanka duvar içi itme yaratır | his/tünelleme | PHYSICS §5 iterasyonlu MTV + özel test (8 yön ardışık dönüş) |

## 8. Karar kaydı (ADR özeti)

| Karar | Gerekçe |
|---|---|
| Godot 4 + GDScript | Hızlı geliştirme, menü/gamepad/ses/export hazır, çapraz platform |
| Motor fiziği yerine özel çekirdek | Tünelleme/köşe/determinizm kontrolü, test edilebilirlik |
| Eksen hizalı dikdörtgen duvarlar | Süpürme çarpışması kapalı formda ve hızlı, köşe durumu net |
| 120 Hz sabit adım + interpolasyon | Her monitörde aynı davranış, düşük gecikme |
| Compatibility (OpenGL) render | Eski donanımda ve Linux dağıtımlarında sorunsuz |
| Çekirdek 64-bit float, `Vector2` yok | Sekmelerde sapma birikmesin |
| Prosedürel (kodla çizilen) görseller | Telif sorunu yok, renk değişimi bedava, keskin |
| Online yok | Kapsam; deterministik çekirdek ileride kapıyı açık bırakır |
| Faz başına dal, rebase merge | Temiz Conventional Commit geçmişi, changelog otomatik |
