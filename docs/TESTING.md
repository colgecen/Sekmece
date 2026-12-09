# Test Planı

Çerçeve: **GUT 9.x** (Godot 4). Komut satırı: `scripts/verify.sh`. Çekirdek testleri başsız (headless) ve hızlıdır.

## 1. Klasörler

| Klasör | İçerik | Ne zaman |
|---|---|---|
| `tests/unit/` | tek sınıf/fonksiyon, milisaniyeler | `quick` ve `full` |
| `tests/sim/` | `Simulation` düzeyi senaryolar, determinizm, silahlar, bot turnuvası | `full` |
| `tests/perf/` | performans ölçümleri (bütçe karşılaştırmalı) | `bench` |

## 2. Yazım kuralları

- Dosya `test_<konu>.gd`, sınıf `extends GutTest`, fonksiyon `test_<davranış>`.
- Rastgelelik **tohumlu** (`Pcg32(12345)`), testte sabit. Hata çıkarsa tohum mesajda yazılı olsun: `assert_true(ok, "seed=%d" % seed)`.
- Float karşılaştırma `assert_almost_eq(a, b, 1e-9)` (bağıl tolerans gerekiyorsa açıkça).
- Her hata düzeltmesi önce **başarısız bir test** ile başlar (`fix(...)` commit'i testi içerir).
- Test yeşil olsun diye çekirdek davranışı gevşetilmez.

## 3. Katalog

### 3.1 Çekirdek (unit)

| ID | Test | Eşik |
|---|---|---|
| U-RNG-1 | `Pcg32` aynı tohum aynı dizi, farklı tohum farklı | tam eşitlik |
| U-RNG-2 | Dağılım eşitliği (1e6 örnek, 16 kova) | her kova ±%1 |
| U-CFG-1 | `balance.json` şema doğrulama: eksik/negatif/tür hatası reddedilir | hata mesajı alan adı içerir |
| U-MAZE-1 | Üretilen her labirent bağlantılı (flood fill) | 500 seed, 4 boyut |
| U-MAZE-2 | Duvar silme oranı | silinen / iç duvar ∈ [0.20, 0.30] |
| U-MAZE-3 | Aynı seed + boyut = aynı harita (bayt eşit) | tam eşitlik |
| U-MAZE-4 | Dış çerçeve eksiksiz | tüm seed'ler |
| U-MAZE-5 | En küçük/en büyük boyut (6x4, 40x22) üretilir, < 50 ms | süre |
| U-SEED-1 | seed kodu gidiş-dönüş, geçersiz karakter reddi, Crockford eşleme (O→0, I/L→1) | tam eşitlik |
| U-WALL-1 | Birleştirilmiş duvar dikdörtgenleri orijinal duvar kümesini birebir kapsar | alan eşitliği |
| U-GEO-1 | `sweep_circle_aabb`: yüz, köşe, teğet, içeride başlama, uzaklaşan ışın | elle hesaplı 40 durum |
| U-GEO-2 | `sat_obb_aabb`: MTV büyüklüğü/yönü, ayrık durum | 40 durum |
| U-DIAL-1 | sayı çarkı aritmetiği: 1-1000 sıkıştırma, hane taşması, hazır değer eşleme | tüm uçlar |
| U-I18N-1 | CSV'de her anahtarın hem `en` hem `tr` değeri dolu, anahtar tekil | tam |
| U-I18N-2 | Dil seçimi: `tr`→tr, `tr_TR`→tr, `en_US`/`de`/`ja`/boş→en, kullanıcı ayarı önceliği | tüm girdiler |
| U-SET-1 | `settings.json` gidiş-dönüş, bozuk dosya → varsayılan + `.bak`, eski sürüm göçü | tam |
| U-STAT-1 | `stats.json` sayaç artışı, bozuk dosya kurtarma | tam |
| U-CTL-1 | Bağlama çakışma algılama (aynı oyuncu, oyuncular arası, mod kapsamı) | tüm durumlar |

### 3.2 Fizik (sim)

| ID | Test | Eşik |
|---|---|---|
| S-BUL-1 | **Tünelleme yok:** 100 000 rastgele mermi (konum, açı, hız ≤ 3x maks.), 200 farklı labirent, 2000 tick (`full`: 100 tick; tamamı `verify.sh fuzz`) | mermi merkezi hiçbir tick'te duvar içinde değil (`r − 1e-6`) |
| S-BUL-2 | **Enerji korunumu:** 10 000 sekme sonrası `|v|` | göreli hata < 1e-9 |
| S-BUL-3 | **Yansıma açısı:** düz yüzeyde `θ_çıkış = θ_giriş` (rastgele 1000 açı, 4 yüz) | < 1e-9 rad |
| S-BUL-4 | **Köşe:** tam köşeye, köşeden 1e-6 yana, "T" ve "L" birleşimlerine atış | sızma yok, yansıma fizik kuralıyla tutarlı |
| S-BUL-5 | **Dar koridor:** iki paralel duvar arasında 45° atış, 1000 sekme | ilerleme sürer, takılma yok, `diag` sayacı 0 |
| S-BUL-6 | **Çift çarpma yok:** yansıma sonrası aynı karede aynı duvara geri çarpma | 0 |
| S-BUL-7 | Mermi ömrü: tam 10.0 sn sonra silinir, slot boşalır | ±1 tick |
| S-FIRE-1 | En çok 5 mermi, 6. ateş reddedilir | tam |
| S-FIRE-2 | Atış aralığı 0.25 sn, tuş basılı tutma tek atış (auto_fire kapalı) | ±1 tick |
| S-FIRE-3 | **Duvar dibinde ateş:** tank duvara dayalı, namlu ucu duvar içinde, mermi duvarın ötesine geçmez | 1000 poz/açı |
| S-FIRE-4 | Kendini vurma: ilk 0.1 sn sahibine çarpmaz, sonra çarpar | ±1 tick |
| S-TNK-1 | **Duvara sızma yok:** rastgele girdilerle 60 sn tank sür, 200 labirent | tank OBB'si duvarla `ε`'dan fazla kesişmez |
| S-TNK-2 | **Kayma:** duvara çapraz sürüş, teğet hız korunur | ≥ %50 |
| S-TNK-3 | **Köşede takılma yok:** duvar köşesine çapraz sür | 2 sn içinde geçer |
| S-TNK-4 | **Yön modu anında dönüş:** dar koridorda 8 yön ardışık dönüş + duvara yaslı dönüşler | sızma/karşıya geçme yok; ortadaki tankta itme 0, yaslıyken ≤ 0.115c |
| S-TNK-5 | Tank-tank itişme, sıkışma çözümü | kimse duvara gömülmez |
| S-HIT-1 | Mermi-tank isabeti: hareketli tank, yüksek hız | kaçırma yok (kapalı form ile doğrula) |
| S-HIT-2 | Kalkan: mermi yansır, tank ölmez, süre sonunda ölür | tam |
| S-DET-1 | **Determinizm:** aynı seed + girdi, 10 000 tick x 2 koşu | her 100 tick'te `state_hash` eşit |
| S-DET-2 | Çizim hızından bağımsızlık: `_process` delta 1/30, 1/60, 1/144, 1/240 | aynı son hash |
| S-DET-3 | Replay: kayıt → oynat | son hash eşit |
| S-ROUND-1 | Tur sonu: ≤ 1 canlı; aynı anda ölüm = berabere, puan yok | tam |
| S-ROUND-2 | Maç sonu: hedefe ilk ulaşan kazanır, 1-1000 aralığı | tam |
| S-ROUND-3 | Yerleşim: tanklar ≥ 3 hücre arayla, duvar içinde değil | 1000 harita |
| S-WPN-* | Her silah için kural testleri (bkz. WEAPONS §4) | |
| S-BOT-* | Bot testleri (bkz. BOTS §4) | |
| S-SMOKE-1 | 8 tank + botlarla 600 tick çalışır, hata/uyarı yok | |

### 3.3 Performans (perf)

| ID | Ölçüm | Bütçe |
|---|---|---|
| P-TICK-1 | 8 tank + 200 mermi `step()` (ortalama ve p99) | ort ≤ 1.5 ms, p99 ≤ 3 ms |
| P-TICK-2 | Normal maç (4 tank + ~20 mermi) | ort ≤ 0.3 ms |
| P-MAZE-1 | 40x22 labirent üretimi | ≤ 50 ms |
| P-BOT-1 | 7 bot düşünme (düşünme tick'i) | ≤ 1 ms |
| P-VIEW-1 | 8 tank + 50 mermi görünüm güncelleme | ≤ 1 ms |

Çıktı: `tests/perf/results.json` (CI'da artifact). Bütçe aşımı `bench`te **uyarı**, ama `T-027` (ve fizik değişikliği PR'ları) için **blokaj**: sebep ve çözüm yazılır.

## 4. Elle QA kontrol listesi (sürüm öncesi, T-105)

- [ ] 60 Hz ve 144/240 Hz monitörde akıcı (kare düşmesi yok), tam ekranda da
- [ ] Windows 10/11 ve 2 Linux dağıtımında (biri eski) açılıyor, `.AppImage` çift tıkla çalışıyor
- [ ] Aynı klavyede 4 oyuncu: tuş hayaletleme (ghosting) olan kombinasyonlar not edildi
- [ ] Xbox ve PlayStation kolu: takınca algılama, çıkarınca duraklama
- [ ] Yön modu **anında** ve **akıcı**: his iyi, dar koridorda takılma yok
- [ ] Fare modu: nişan, ateş, sağ tık hareketi
- [ ] Tuş atama: çakışma uyarısı, değiş tokuş, varsayılana dön, yeniden başlatınca kalıcı
- [ ] TR sistem dilinde Türkçe, başka dilde (ör. Almanca) İngilizce açılıyor; elle değiştirme çalışıyor; metin taşması yok
- [ ] Tur sayısı çarkı 1, 5, 10, 20, 999, 1000; harita 6x4 ve 40x22 oynanabilir
- [ ] Bot sayısı 0 ve 7, üç zorluk, botlar takılmıyor
- [ ] Maç sonu: ZAFER ve YENİLGİ durumu, sol sütun "Sen", gecikmesiz kararma
- [ ] Ana ekran istatistikleri maçlardan sonra doğru artıyor, yeniden açınca kalıyor
- [ ] Bozuk `settings.json` ile açılış çöküyor mu (çökmemeli)
- [ ] Replay: "Son Turu İzle" son turu birebir oynatıyor
- [ ] 1280x720, 1920x1080, 2560x1440, 21:9: hizalama temiz
- [ ] Silahların hepsi en az 3 kez denendi, anormal davranış not edildi
- [ ] 30 dakika kesintisiz oyun: bellek büyümüyor (profil)

## 5. Test çıktısı ve bildirim

Başarısız testte ajan şunu raporlar: test ID, tohum, beklenen/gerçek, **kök neden hipotezi**. "Tekrar çalıştırınca geçti" kabul edilmez (kararsız test = hata).
