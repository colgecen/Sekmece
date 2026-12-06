---
name: tank-art
description: Tank, mermi, efekt veya ölüm animasyonu çizerken kullan. Kodla çizilen vektör tasarım ölçüleri, renk paleti, animasyon süreleri ve önizleme sahnesi.
---

# Tank ve Efekt Çizimi

Kaynak: `docs/TANKS.md`. Her şey **kodla çizilir** (`Polygon2D`/`Line2D`), dış görsel dosyası yok, orijinal oyundan hiçbir şey kopyalanmaz.

## Ölçüler (tank yerel çerçevesi, +X = namlu yönü, birim hücre)

- Toplam 0.40 x 0.28 (çarpışma kutusuyla aynı), namlu çarpışmaya girmez.
- Paletler: 2 adet, 0.40 x 0.07, merkez y = ±0.105, `#20242A`, tırtıl `#2C3138`.
- Gövde: 0.36 x 0.20, yarıçap 0.04, **oyuncu rengi**, kontur %35 koyu.
- Kule: daire r 0.085, merkez (−0.01, 0), oyuncu rengi %12 açık.
- Namlu: x 0.04 → 0.30, yarım genişlik 0.025, `#3A4048`, uç (0.26-0.30) oyuncu rengi %35 koyu.
- Burun şeridi: ön kenarda 0.03, oyuncu rengi %20 açık (yön okunsun).
- Mermi doğuş noktası (0.30, 0).

## Palet (12)

`#E5484D` `#F28C28` `#F0E442` `#8BC34A` `#009E73` `#2EC4B6` `#56B4E9` `#3B82F6` `#7C5CFF` `#CC79A7` `#E5E7EB` `#8A8F98`. Varsayılan: P1 mavi, P2 kırmızı, P3 yeşil, P4 sarı. Çakışmada (ΔE < 12) sonradan gelen sıradaki boş renge geçer.

## Animasyonlar

Hareket: palet tırtılı mesafeyle kayar. Ateş: namlu geri tepme −0.03 (0.08 sn geri, 0.12 sn dönüş) + 2 karelik alev + 0.5 sn duman. Doğuş: ölçek 0.6→1 (0.25 sn, kontrol anında açık). Kalkan: r 0.30 halka 2 Hz nabız, son 1 sn yanıp söner. Ölüm: 6 parça (iki gövde yarısı, kule, namlu, iki palet), hız 0.5-2 c/sn, ±6 rad/sn, duvardan seker, 2.5 sn solar, yanık izi.

## Kurallar

1. Düğümleri **bir kez** kur, renk değişince yalnız `color` güncelle. Kare başına `_draw` yeniden çizimi yok (efekt hariç).
2. Poz **interpolasyonlu** (`lerp(prev, curr, alpha)`), açı en kısa yoldan.
3. Kozmetik rastgelelik **ayrı RNG** (çekirdek RNG'sine dokunma, determinizm testi bozulmasın).
4. Gölge, parıltı, gradyan yok (`ui-style` ile aynı düz stil).
5. Palet izi: tank başına halka tamponu ≤ 200 nokta.
6. Yüksek kontrast mermi ve tank numaraları erişilebilirlik ayarlarına bağlı.

## Doğrulama

- `tools/tank_preview.tscn` sahnesini aç: 12 renk x (duran, ateş, kalkan, ölüm) x (1x, 0.5x, 0.25x). **Ekran görüntüsünü PR'a ekle.**
- 0.25x ölçekte ön yön okunuyor mu?
- Renk körü simülasyonunda (deutan/protan/tritan) en az 8 renk ayırt ediliyor mu?
- 8 tank + 5'er mermi çizim süresi < 1 ms mi?
