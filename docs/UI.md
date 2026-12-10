# Arayüz Tasarımı

Hedef: orijinal TankTrouble'ın sade, hızlı, ne yaptığı belli arayüzü, biraz daha gelişmiş. Kullanıcı hiçbir ekranda "şimdi ne yapmalıyım?" diye düşünmemeli. **Koyu tema varsayılandır; açık tema seçilebilir.**

## 1. Yasaklar (yapay zeka klişesi arayüz yok)

Bunlardan biri görülürse görev kabul edilmez:

- Gradyan arka plan/düğme, neon parıltı (`glow`), bulanık cam (`blur`), büyük yumuşak gölgeler
- Mor-mavi "AI" paleti, rengarenk vurgu. **Tek vurgu rengi** var
- Aşırı yuvarlak köşe (en çok **4 px**), kart içinde kart, her şeye çerçeve
- Emoji, süs ikonları, dekoratif parçacık/yıldız, "✨"
- Ortalanmış kahraman başlığı + alt açıklama paragrafı, doldurma metin ("Harika bir deneyim için…")
- Gereksiz animasyon: menü geçişleri en çok 120 ms, yalnız opaklık. Zıplama, kayma, ölçek yok
- Her şeyin ortada olması: menüler **sola hizalı** liste
- Birden çok yazı tipi, süslü başlık fontu
- Anlamsız kısaltma, belirsiz simge-yalnız düğme (ikonlar her zaman metinli ya da ipucu metinli)

Gerekli olan: net hiyerarşi, tutarlı aralık, klavye/gamepad ile tam gezinti, odak göstergesi, kısa ve doğrudan metin.

## 2. Tasarım belirteçleri (tokens)

`src/ui/theme/tokens.gd` içinde tek yerde tanımlı. Elle renk/boyut yazılmaz.

| Belirteç | Değer | Kullanım |
|---|---|---|
| `bg` | `#121417` | uygulama zemini |
| `surface` | `#1A1D21` | paneller |
| `surface_2` | `#22262B` | girdi alanları, hover |
| `border` | `#2E333A` | 1 px çizgiler |
| `text` | `#E6E8EB` | ana metin |
| `text_muted` | `#8B929B` | ikincil metin |
| `accent` | `#5EA1FF` | tek vurgu: seçili öğe, odak, ana düğme |
| `win` | `#4ADE80` | ZAFER (yalnız anlam rengi) |
| `lose` | `#F87171` | YENİLGİ (yalnız anlam rengi) |
| `radius` | `4 px` | tüm köşeler |
| `space` | `8 px` ızgara | aralıklar 8/16/24/32 |
| `border_w` | `1 px` | |

Yukarıdaki değerler **koyu** temadır (varsayılan). **Açık** tema Ayarlar > Görüntü > Tema'dan seçilir ve aynı belirteçleri şu değerlerle kullanır: `bg #F3F4F6`, `surface #E8EAEE`, `surface_2 #FFFFFF`, `border #C3C8D0`, `text #16181C`, `text_muted #565E69`, `accent #1A63CC`, `win #126C34`, `lose #B91C1C`. Mermi mürekkebi koyu temada beyaz, açık temada siyahtır. Panel arkasındaki örtü koyu temada siyah (%55), açık temada zemin rengidir (%80).

Kontrast: metin/zemin en az **WCAG AA 4.5:1**. Doğrulama T-050'de betikle yapılır.

Yazı tipi: **Barlow Semi Condensed** (SIL OFL), 400 ve 600 ağırlık. Türkçe karakterler (`ğ ş ı İ ö ü ç`) ve `ZAFER/YENİLGİ` büyük harfleri (`İ`) görsel testle doğrulanır. Boyutlar: 14 (yardımcı) / 16 (gövde) / 20 (başlık) / 32 (ekran başlığı) / 64 (skor). Lisans dosyası `assets/fonts/` yanında durur.

## 3. Genel bileşenler

| Bileşen | Kural |
|---|---|
| Düğme | metin etiketli, 40 px yükseklik, ana eylem `accent` dolgu, diğerleri `surface_2` + çizgi. Odakta 2 px `accent` çerçeve |
| Menü satırı | sola hizalı metin, seçili satırda sol kenarda 3 px `accent` çubuk |
| Segmentli seçici | 2-5 seçenek yan yana, seçili olan `accent` dolgu. (Zorluk, Boyut, Kural seti) |
| Adım seçici | `-` değer `+`, klavyeyle ←/→ (Bot sayısı) |
| **Sayı çarkı** | bkz. §5 |
| Renk seçici | 12 kare + "Özel" karesi, seçili karede 2 px beyaz çerçeve |
| Anahtar (toggle) | 36x20, açıkken `accent` |
| İpucu | 600 ms bekleyince, sade kutu |

Gezinti: ↑/↓ satırlar, ←/→ değer, Enter seç, Esc geri. Gamepad: D-pad/çubuk gezin, A seç, B geri. Fare ile de tam kullanılabilir.

## 4. Ekranlar

### 4.0 Açılış

Simge, altında oyunun adı, altında tek satır tanım; ortalanmış, tema zemininde. 1.2 sn görünür, 0.25 sn'de solar; herhangi bir tuşla geçilir. Motorun logosu gösterilmez (ilk an düz koyu zemin).

### 4.1 Ana ekran

```
┌──────────────────────────────────────────────────────────┐
│                                                          │
│  SEKMECE                              MAÇ    ZAFER  YENİLGİ
│                                        42     27      15 │
│  Oyna                                                    │
│  Antrenman                                               │
│  Ayarlar                                                 │
│  Çıkış                                                   │
│                                                          │
│                                          v0.1.0   TR ▾   │
└──────────────────────────────────────────────────────────┘
```

- Sol: wordmark (düz metin, 32 px, 600) ve menü listesi. Sağ üst: üç sayılık istatistik şeridi. Sağ alt: sürüm.
- Arka planda **yavaş, bulanık olmayan** bir demo: bot-bot maçı değil, yalnızca sabit labirent çizgisi (düşük opaklık) yeterli. Süs yok.

### 4.2 Maç Ayarları

```
┌──────────────────────────────────────────────────────────┐
│ Maç Ayarları                                             │
│                                                          │
│ Tur sayısı     [5] [10] [20]     ▲ ▲ ▲ ▲                 │
│                                  0 0 1 0   ← çark        │
│                                  ▼ ▼ ▼ ▼                 │
│ Harita boyutu  [Küçük][Orta][Büyük][Dev][Özel]           │
│ Bot sayısı     [-] 1 [+]                                 │
│ Zorluk         [Kolay][Normal][Zor]                      │
│ Kural seti     [Klasik][Kaos][Sadece Mermi][Hızlı]       │
│ Harita kodu    [ K7F2-9QXM ]  [Rastgele]                 │
│                                                          │
│ Oyuncular      ■ Oyuncu 1  Klasik   [Renk]   [+ Oyuncu]  │
│                                                          │
│ [Geri]                                         [Başlat]  │
└──────────────────────────────────────────────────────────┘
```

- Sağda **canlı harita önizlemesi** (küçük, çizgi çizim): seed ve boyuta göre güncellenir.
- Sınır dışı değerler engellenir (toplam tank > 8 olamaz), gerekçe satır altında kısa uyarı.
- Kaydedilir: son seçimler `settings.json`'da hatırlanır.

### 4.3 Ayarlar

Sekmeler: **Kontroller · Ses · Görüntü · Erişilebilirlik · Dil · Gelişmiş Maç**. Kontroller sekmesi `CONTROLS.md` §4.

- İçerik ortalanmış, 700 px genişliğinde tek sütundur.
- Sekmeler ve oyuncu seçici kutu değil, altı çizili yazıdır; kutular yalnız değer seçimlerinde kullanılır. Oyuncu adlarının yanında tank renginde bir kare durur.
- Tuş ataması "Eylem · Tuş · İkinci Tuş" başlıklı bir tablodur; boş yuvalar çerçevesiz ve soluktur.

### 4.4 Oyun içi

- Üstte ince skor şeridi: renkli kutu + skor, hedef tur sayısı ortada küçük. Her şey yarı saydam değil, düz.
- Esc: duraklatma paneli (Devam, Ayarlar, Ana Menü). Oyun gerçekten durur.
- Debug kaplaması (F3): tick süresi, mermi sayısı, seed, FPS.

### 4.5 Maç sonu

```
┌──────────────────────────────────────────────────────────┐
│ (oyun arkada, %55 kararmış)                              │
│                                                          │
│  ZAFER                         Bot 1     ■   7           │
│  ■ Sen                         Bot 2     ■   4           │
│  10                            Bot 3     ■   2           │
│                                                          │
│  En Çok Kendini Vuran: Bot 2 (3)                         │
│                                                          │
│  [Tekrar Oyna]  [Son Turu İzle]  [Ana Menü]              │
└──────────────────────────────────────────────────────────┘
```

- **Sol sütun her zaman Oyuncu 1 ("Sen")**, üstünde `ZAFER` (`win`) veya `YENİLGİ` (`lose`), büyük skor (64 px).
- Sağ sütun: diğerleri skora göre azalan.
- Gecikmesiz: ≤ 100 ms kararma, odak "Tekrar Oyna"da, girdi hemen.

## 5. Sayı çarkı (kasa şifresi)

`src/ui/components/number_dial.gd`

- 4 hane (0001-1000). Her haneye bir `▲` üstte, `▼` altta. Basılı tutunca tekrar (ilk 400 ms sonra 80 ms'de bir).
- Fare tekerleği hane üstünde, ←/→ hane seç, ↑/↓ değer, rakam tuşu doğrudan yazar.
- Değer 1 altına inmez, 1000'i aşmaz (hane taşması yok sayılır, sıkıştırılır).
- Hazır düğmeler (5/10/20) çarkı **anında** günceller, çark değeri hazır değerle eşleşirse düğme seçili görünür.
- Çekirdek mantığı (`clamp`, hane aritmetiği) test edilebilir saf sınıfta, bileşen yalnız çizer.

## 6. Metin ve ton

- Kısa, doğrudan, fiil odaklı: "Başlat", "Tekrar Oyna". "Hadi başlayalım!" yok.
- Büyük harf yalnız ZAFER/YENİLGİ (ve İngilizce VICTORY/DEFEAT) için.
- Her metin `tr()` anahtarıdır, hem TR hem EN tamdır (bkz. `i18n-tr-en`).

## 7. Çözünürlük ve ölçekleme

- Tasarım çözünürlüğü 1280x720, **stretch mode `canvas_items`, aspect `keep`**.
- 1920x1080 ve 2560x1440 ve 21:9'da harita bozulmaz (siyah bant olabilir). 4K'da keskinlik korunur (yazı vektör).
- Arayüz ölçeği ayarı (%90-%150) Görüntü sekmesinde.

## 8. Kabul listesi (her UI görevi için)

- [ ] Yasaklar listesinden hiçbiri yok
- [ ] Yalnız belirteç renkleri/boyutları kullanıldı
- [ ] Klavye + gamepad + fare ile tamamen kullanılabilir, odak görünür
- [ ] TR ve EN tam, taşma yok (en uzun metinle test)
- [ ] 1280x720 ve 1920x1080'de ekran görüntüsü alındı, hizalama temiz
- [ ] Yeni görünüm ≤ 1 ms ek kare süresi (profil ile)
