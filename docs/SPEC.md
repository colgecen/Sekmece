# Ürün Şartnamesi

Bu belge **ne** yapılacağını anlatır. Sayılar `data/balance.json`'dadır, burada örnek değerler verilir.

## 1. Özet

Tepeden görünümlü labirentte tanklar savaşır. Mermiler duvarlardan seker, mermi kimi vurursa o ölür (kendi mermin dahil). Turda son hayatta kalan puan alır. Hedef tur sayısına ilk ulaşan maçı kazanır. Tamamen offline.

Hedefler: **aşırı akıcı** (hiçbir koşulda kare düşmesi/takılma yok), **kusursuz sekme fiziği**, **sade ve net arayüz**, **yapılandırılabilir kontroller**.

## 2. Oyun modları

| Mod | Açıklama |
|---|---|
| Maç | 1-4 yerel insan + 0-7 bot, toplam en çok 8 tank. Hedef tura ilk ulaşan kazanır |
| Antrenman | Tek oyuncu, rakipsiz, ölümsüz. Mermi yolu önizlemesi açık (bkz. §9) |

Online/LAN **yoktur**.

## 3. Maç ayarları

Maç Ayarları ekranı (bkz. `UI.md`):

| Ayar | Seçenekler | Varsayılan |
|---|---|---|
| Tur sayısı | Hazır **5 / 10 / 20**, ya da çarkla **1-1000** | 10 |
| Harita boyutu | Küçük 8x5, Orta 12x7, Büyük 18x10, Dev 28x16, Özel (6x4 … 40x22) | Orta |
| Bot sayısı | 0-7 (insanlarla toplam ≤ 8) | 1 |
| Bot zorluğu | Kolay / Normal / Zor (tüm botlar için ortak) | Normal |
| Kural seti | Klasik / Kaos / Sadece Mermi / Hızlı (bkz. §6) | Klasik |
| Harita kodu (seed) | 8 karakterlik kod ya da Rastgele | Rastgele |
| Oyuncular | 1-4 yerel insan, her biri: renk + kontrol modu | 1 oyuncu |

Tur sayısı çarkı ("kasa şifresi"): her hane için yukarı/aşağı ok, 4 hane, değer sınırı 1-1000. Hazır 5/10/20 düğmeleri çarkı doldurur. İkisi aynı değeri düzenler.

## 4. Tur ve maç akışı

1. **Tur başlangıcı:** yeni harita (veya aynı seed'den sıradaki), tanklar birbirinden en az 3 hücre uzakta rastgele yerleşir. Kontrol anında açık, geri sayım yok. Yerel oyuncu 1'in tankı ilk 0.8 sn bir halkayla işaretlenir.
2. **Tur sonu:** canlı tank sayısı ≤ 1 olunca. Son ölümden sonra 1.0 sn ağır çekim (ölçek 0.3) oynar, sonra yeni tur hemen başlar. Kazanan +1 puan. Herkes aynı anda ölürse **berabere**, puan yok.
3. **Maç sonu:** biri hedef tur sayısına ulaşınca. Bkz. §5.
4. Maç sırasında Esc ile duraklatma: Devam / Ana Menü.

## 5. Maç sonu ekranı

- Maçı bitiren son vuruş anında ekran **hafifçe kararır** (siyah %55), **bekleme yok**: kararma ≤ 100 ms, girdi hemen etkin, patlama animasyonu arkada oynamaya devam eder.
- **Sol sütun her zaman "biz"** (Oyuncu 1): üstte **ZAFER** (yeşil) ya da **YENİLGİ** (kırmızı), altında büyük skor.
- **Sağ sütun:** diğer katılımcılar, skora göre azalan, renk kutusu + ad + skor.
- Altta: **Tekrar Oyna**, **Ana Menü**, **Son Turu İzle** (replay).
- İsteğe bağlı satırlar (T-059): "En Çok Kendini Vuran", "Keskin Nişancı", "En Çok Sıkan".
- Kazanma tanımı: Oyuncu 1 hedef tura **ilk ulaşan** ise ZAFER. Başka biri ulaşırsa YENİLGİ. (Çok yerel oyunculu maçta bile "biz" = Oyuncu 1.)

## 6. Kural setleri

| Set | Fark |
|---|---|
| Klasik | `balance.json` varsayılanları, silah kutusu normal sıklıkta |
| Kaos | silah sıklığı yüksek, mermi ömrü 15 sn, tank başına 8 mermi |
| Sadece Mermi | silah kutusu yok |
| Hızlı | tank hızı x1.3, mermi hızı x1.3, tur bitiş gecikmesi 0.5 sn |

Özel ayarlar (mermi sayısı, ömür, hız çarpanları, silah sıklığı) Ayarlar > Gelişmiş Maç'ta düzenlenir ve "Özel" kural seti olarak görünür.

## 7. Harita

- Izgara labirent. Algoritma: Recursive Backtracker (yinelemeli, yığın tabanlı), seed ile deterministik.
- Üretimden sonra **iç duvarların %20-30'u** rastgele silinir (döngüler oluşsun diye), **bağlantı korunur** (her hücreye ulaşılabilir).
- Dış çerçeve duvarları silinmez.
- Seed: 8 karakter (Crockford base32). Aynı seed + aynı boyut = aynı harita. Seed arayüzde gösterilir ve girilebilir.
- Büyük haritada kamera tüm haritayı ekrana sığdırır (ölçeklenir); fizik hücre biriminde olduğu için his değişmez.

## 8. Tank

- Tek gövde tasarımı, **renk seçilebilir** (bkz. `TANKS.md`). 12 hazır renk + özel renk. Aynı renkli iki tank oluşursa sonradan eklenen otomatik farklı renge geçer.
- Tek vuruşta ölür. Can sistemi yok.
- Hareket ve ateş sayıları `balance.json`: ileri 1.8 hücre/sn, geri 1.2, dönüş 300°/sn; mermi 3.5 hücre/sn, ömür 10 sn, tank başına en çok 5 mermi, atışlar arası ≥ 0.25 sn, kendini vurma gecikmesi 0.1 sn.
- Kontrol modları: Klasik, Yön, Fare (bkz. `CONTROLS.md`).

## 9. Ekstra özellikler (onaylananlar)

1. **Tekrar (replay):** her turun girdileri kaydedilir (son 3 tur). Maç sonunda "Son Turu İzle". Normal ve yavaş çekim.
2. **Antrenman + mermi yolu önizlemesi:** nişan alırken mermi yolu 3 sekmeye kadar çizilir. Yalnız antrenmanda.
3. **Harita kodu (seed):** paylaşılabilir.
4. **Kural setleri:** §6.
5. **Erişilebilirlik:** renk körü dostu palet (varsayılan palet zaten ayırt edilebilir), tank numaraları, ekran sarsıntısını kapatma, ağır çekimi kapatma, yüksek kontrast mermi.
6. **İstatistik:** ana ekranda maç/zafer/yenilgi; maç sonunda eğlenceli unvanlar.
7. **Sıfır bekleme:** yeni tur hazır, yükleme ekranı yok.

## 10. Silahlar

Haritada rastgele kutular çıkar. Ayrıntı `WEAPONS.md`: Lazer, Frag Bombası, Makineli Tüfek, Güdümlü Füze, Uzaktan Kumandalı Füze, Kalkan. Tank bir anda tek silah taşır, kullanınca biter.

## 11. Botlar

Mermi yörüngesini kendi fizik çekirdeğimizle simüle eden botlar. Üç zorluk. Ayrıntı `BOTS.md`.

## 12. Ana ekran ve istatistikler

Ana ekranda **oynanan maç, zafer, yenilgi** görünür. `user://stats.json` içinde saklanır. Maç = bitirilmiş maç (terk edilen sayılmaz). Zafer/yenilgi §5'teki tanıma göre.

## 13. Dil

Türkçe ve İngilizce. Açılışta işletim sistemi dili okunur: `tr` ise Türkçe, başka her şey İngilizce. Ayarlar'da elle seçme: Otomatik / Türkçe / English. Bkz. skill `i18n-tr-en`.

## 14. Tema

Koyu (varsayılan) ve açık tema; Ayarlar > Görüntü'den seçilir. Bkz. `UI.md`.

## 15. Ayarlar (özet)

Kontroller (oyuncu başına mod + tuş atama), Ses (ana, efekt), Görüntü (tam ekran, dikey senkron, ekran sarsıntısı, ağır çekim), Erişilebilirlik, Dil, Gelişmiş Maç. Hepsi `user://settings.json` içinde, sürüm numaralı; bozuk dosyada varsayılana dönülür ve bozuk dosya `.bak` olarak saklanır.

## 16. Performans hedefleri

- Hedef donanım: 2015 sonrası orta sınıf dizüstü, entegre ekran kartı, OpenGL 3.3 (Compatibility).
- Çizim: monitör yenileme hızında (60-240 Hz) **kare düşmesi yok**, normal maçta CPU kare süresi < 2 ms.
- Fizik tick bütçesi: 8 tank + 200 mermi için **≤ 1.5 ms** (bkz. `ARCHITECTURE.md` R1).
- Girdi gecikmesi: tuş → hareket en çok 1 sim tick (8.3 ms) + 1 kare.
- Açılış: ana menü < 2 sn. Tur geçişi: yükleme yok (< 1 kare takılma).

## 17. Kapsam dışı (bilerek)

Online/LAN, hesap sistemi, tank kozmetik mağazası, hayalet modu, harita temaları (neon/çöl/kar), mobil. İleride değerlendirilebilir, şimdi **yok**.
