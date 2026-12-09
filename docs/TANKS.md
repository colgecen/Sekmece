# Tank, Mermi ve Efekt Tasarımı

Tüm görseller **kod ile çizilir** (vektör, `Polygon2D`/`Line2D` düğümleri). Dış görsel dosyası yok: her renkte keskin, her çözünürlükte net, telif sorunu yok, renk değiştirmek tek değişken.

Birim: hücre (c). `cell_px = 90` iken 1c = 90 px. Aşağıdaki ölçüler **tankın yerel çerçevesindedir**: orijin = tank merkezi, **+X = namlu yönü** (açı 0°).

## 1. Tank gövdesi

Genel boyut (çarpışma kutusuyla aynı): **0.40c uzunluk x 0.28c genişlik** (36 x 25 px @ 90). Namlu çarpışmaya girmez.

| Katman (alttan üste) | Şekil | Ölçü (c) | Renk |
|---|---|---|---|
| 1. Paletler (2 adet) | dikdörtgen, köşe yarıçapı 0.02 | uzunluk 0.40, kalınlık 0.07, merkez y = ±0.105 | `#20242A`, tırtıl izleri `#2C3138` |
| 2. Gövde | yuvarlak dikdörtgen, yarıçap 0.04 | 0.36 x 0.20 (paletler arasında) | **oyuncu rengi** |
| 3. Gövde çizgisi | 1 px kontur | gövdeyle aynı | oyuncu rengi %35 koyu |
| 4. Kule | daire | yarıçap 0.085, merkez (−0.01, 0) | oyuncu rengi %12 açık, kontur %35 koyu |
| 5. Namlu | dikdörtgen | x: 0.04 → 0.30, yarım genişlik 0.025 | `#3A4048` |
| 6. Namlu ucu | dikdörtgen | x: 0.26 → 0.30 | oyuncu rengi %35 koyu |
| 7. Numara rozeti (isteğe bağlı) | kulenin üstüne 1-8 rakamı | yükseklik 0.09 | `#FFFFFF` ya da `#000000` (kontrasta göre) |

- Ön yön okunur olmalı: namlu + gövdenin ön kenarında 0.03c'lik açık **burun şeridi** (oyuncu rengi %20 açık), böylece küçük haritada da hangi yöne baktığı belli.
- Gölge **yok** (UI yasakları gibi düz stil). Zeminle ayrışma kontur ve palet koyuluğundan gelir.
- Mermi doğuş noktası (`Marker`): **(0.30, 0)**.

## 2. Renk paleti (12 hazır renk)

Koyu zeminde ve birbirleriyle ayırt edilebilir olacak şekilde seçildi (renk körlüğü simülasyonuyla T-034'te doğrulanır).

| # | Ad (TR / EN) | Hex |
|---|---|---|
| 1 | Kırmızı / Red | `#E5484D` |
| 2 | Turuncu / Orange | `#F28C28` |
| 3 | Sarı / Yellow | `#F0E442` |
| 4 | Limon / Lime | `#8BC34A` |
| 5 | Yeşil / Green | `#009E73` |
| 6 | Turkuaz / Teal | `#2EC4B6` |
| 7 | Gök / Sky | `#56B4E9` |
| 8 | Mavi / Blue | `#3B82F6` |
| 9 | Mor / Violet | `#7C5CFF` |
| 10 | Pembe / Pink | `#CC79A7` |
| 11 | Beyaz / White | `#E5E7EB` |
| 12 | Gri / Gray | `#8A8F98` |

- Varsayılan atama: Oyuncu 1 **Mavi**, Oyuncu 2 **Kırmızı**, 3 **Yeşil**, 4 **Sarı**; botlar kalan paletten sırayla.
- Özel renk: HSV seçici. Çok koyu (V < 0.35) renkler zeminle karıştığı için seçici V'yi 0.35'e sıkıştırır, çok soluk (S < 0.15 ve V > 0.9 dışında) uyarı verir.
- Çakışma kuralı: iki tank aynı renkteyse (ΔE < 12) sonradan gelen otomatik sıradaki boş palet rengine geçer ve bir bildirim satırı gösterilir.
- **Erişilebilirlik:** "Tank Numaraları" açıkken §1 katman 7 çizilir (gövdeyle dönmez, hep dik). "Tank Desenleri" açıkken kulede renkten bağımsız işaret çizilir (kuleyle döner), sırasıyla: 1 nokta, 2 nokta, 3 nokta, halka, çizgi, artı, üçgen, kare. İkisi de varsayılan kapalı (`tank_marks.gd`, `tank_badge.gd`, `tank_pattern.gd`).

## 3. Mermi

- Daire, yarıçap **0.045c** (4 px). Dolgu **zeminin mürekkep rengi**: koyu zeminde beyaz, açık zeminde siyah (`Tokens.ink_for`). Sahibini renkli halka (0.012c) ve iz belirtir.
- **Yüksek kontrast** ayarı açıkken: yarıçap +%25, halka daha kalın (0.016c).
- İz (trail): son 6 konum, opaklık 0.35 → 0, çizgi kalınlığı mermiden ince. Sekme anında iz kırılır (düz çizgi bükülür, ışınlanma izi yok).
- Sekme: duvarda 2 kare süren küçük beyaz kıvılcım (3 çizgi parçası), isteğe bağlı kapatılabilir.
- Frag parçacıkları ve makineli tüfek mermisi: yarıçap 0.03c, aynı stil.

## 4. Animasyonlar

| Olay | Animasyon | Süre |
|---|---|---|
| Hareket | palet tırtılları gidilen mesafeyle kayar (ilerleme = mesafe / 0.08c) | sürekli |
| Ateş | namlu **geri tepme** −0.03c, hızlı geri gelir | 0.08 sn geri, 0.12 sn dönüş |
| Ateş | **namlu alevi**: beyaz-sarı üçgen, uzunluk 0.12c | 2 kare (~0.04 sn) |
| Ateş | küçük duman: 3 yarı saydam daire, büyüyüp solar | 0.5 sn |
| Doğuş | gövde ölçeği 0.6 → 1.0 (kontrol anında açık) | 0.25 sn |
| Yerel oyuncu işareti | tur başında tank çevresinde ince halka (yarıçap 0.32c) | 0.8 sn |
| Kalkan | tank çevresinde halka yarıçap 0.30c, 2 px, oyuncu rengi %90, içi %16 dolu, 2 Hz nabız | süre boyunca, son 1 sn yanıp söner |
| Ölüm | bkz. §5 | 2.5 sn |

## 5. Ölüm (parçalanma)

Vurulan tank **6 parçaya** ayrılır: gövde (2 yarım), kule, namlu, 2 palet. Her parça:

- Rastgele hız 0.5-2.0 c/sn (merminin geliş yönünün yarım küresinde ağırlıklı), rastgele dönüş ±6 rad/sn.
- **Duvarlardan seker** (kozmetik, çekirdek dışı; aynı duvar sorgusu, basit daire yaklaşımı, enerji kaybı %30), sürtünme ile yavaşlar.
- 2.5 sn içinde opaklık 1 → 0.
- Yere **yanık izi**: koyu elips yarıçap ~0.2c, opaklık 0.5, turun sonuna kadar kalır.
- Kozmetik rastgelelik **ayrı** bir RNG kullanır (çekirdek RNG'sini tüketmez, determinizm bozulmaz).
- Duman: yanık izinden 1.5 sn yükselen 4-5 soluk daire.
- Son tankın ölümünde: ağır çekim + hafif ekran sarsıntısı (ayarla kapatılabilir). Sarsıntı 0.25 sn, genlik 0.02c, azalan.

## 6. Palet izleri

- Tank hareket ettikçe zemine iki ince çizgi (0.015c kalın) bırakır, opaklık 0.18 → 0 (3 sn).
- Çizgiler `Line2D` ile tank başına en çok 200 nokta halka tamponunda tutulur (bellek ve çizim sınırlı).
- Çok oyunculu büyük haritada kapatılabilir (Görüntü > Palet izleri).

## 7. Teknik uygulama

- `src/game/tank_view.gd`: `Node2D`. Alt düğümler `Polygon2D`/`Line2D` olarak **bir kez** oluşturulur; renk değişince yalnız `color` özellikleri güncellenir. Her karede `_draw` ile yeniden çizim **yok** (yalnız efektlerde).
- Poz, `Simulation`'dan interpolasyonla okunur (`lerp(prev, curr, alpha)`), açı için en kısa yoldan lerp.
- Kule açısı (`turret_angle`) gövdeden ayrı düğüm dönüşüyle uygulanır (fare modu).
- Anti-aliasing: Compatibility render modunda `rendering/anti_aliasing/quality/msaa_2d` ve `Line2D.antialiased` ayarları T-034'te doğrulanır. Bir platformda desteklenmiyorsa kontur kalınlığıyla yumuşat.
- **Önizleme sahnesi:** `tools/tank_preview.tscn`: 12 rengin hepsi, her durumda (duran, ateş, kalkan, ölüm), 3 ölçekte (1x, 0.5x, 0.25x) yan yana. Her tank görevi bu sahnenin ekran görüntüsüyle kabul edilir.

## 8. Kabul listesi

- [ ] Her 12 renkte tank ön yönü 0.25x ölçekte bile okunabiliyor
- [ ] Renk körü simülasyonunda (deutan, protan, tritan) en az 8 renk birbirinden ayırt ediliyor
- [ ] Önizleme sahnesi ekran görüntüsü PR'a eklendi
- [ ] 8 tank + 5'er mermi sahnede CPU kare süresi < 1 ms (çizim kısmı)
- [ ] Ölüm animasyonu çekirdek RNG'sini ve determinizm testini etkilemiyor

## 9. Ölçüm notları (T-034)

- **Renk körlüğü** (`python3 tools/check_palette.py`, Machado 2009 + CIEDE2000, eşik ΔE 12): ayırt edilebilen en büyük küme normal 12, deutan 8, protan 8, tritan 9. Tritanda P1 mavi ile P3 yeşil ΔE 11.8 (sınırda).
- **Kenar yumuşatma:** Compatibility (GLES3) 2D MSAA desteklemiyor (motor uyarı veriyor). Dolguların çevresine aynı renkte ince yumuşatılmış çizgi çizilir; namlu gibi ince eğik kenarlarda küçük basamak görülebilir.
- **Küçük ölçek:** 0.25x'te namlu koyu gri olduğu için ön yön zor okunur; en büyük harita 1280x720'de yaklaşık 0.33x ölçeğe denk gelir.
- Ölüm ve izler `src/game/wreckage.gd` ve `track_view.gd` içindedir. Parçaların yönü ölüm olayının vuruş noktasından çıkarılır; lazer ve patlamada vuranın yönü alınır.
