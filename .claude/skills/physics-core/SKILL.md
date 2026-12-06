---
name: physics-core
description: src/core altındaki fizik, harita ve simülasyon koduna dokunurken kullan. Süpürmeli çarpışma, sabit adım, determinizm, 64-bit float ve performans kuralları.
---

# Fizik Çekirdeği Kuralları

Önce `docs/PHYSICS.md`'yi oku. Bu skill ihlal edilmemesi gereken kuralların kısa listesidir.

## Değişmezler

1. **Birim hücre.** Piksel çekirdekte yok.
2. **64-bit `float` alanlar**, `Vector2` yok (32-bit).
3. **120 Hz sabit adım**, `DT = 1/120`. Ağır çekim yalnız birikimi ölçekler, DT değişmez.
4. **Süpürmeli çarpışma.** Mermi duvarı atlayamaz. Konum testi yetmez.
5. **Determinizm.** Global `randf()`, `Time`, `OS` yok. Rastgelelik `Pcg32`. Aynı seed + girdi = aynı `state_hash`.
6. **Node yok** (`RefCounted`). Sahne ağacı, `Input`, sinyal bağımlılığı yok.
7. **Tick içinde ayırma yok.** Havuz, yeniden kullanılan dizi.
8. Oynanış sayıları `balance.json`'dan.

## Yeni fizik özelliği yazarken

1. `docs/PHYSICS.md`'de kuralı bul/ekle (ayrı `docs(physics)` commit'i).
2. **Önce test** (`tests/sim/` ya da `tests/unit/`), kırmızı gör.
3. En küçük kodu yaz, yeşile çevir.
4. Fuzz testi ekle (rastgele tohumlu, tohum hata mesajında).
5. Benchmark (`verify.sh bench`): bütçeyi aştıysa nedenini raporla.
6. `state_hash` determinizm testi yeşil mi kontrol et.

## Sık hatalar

| Hata | Belirti | Çözüm |
|---|---|---|
| Yansıma sonrası aynı duvara `t=0` çarpma | mermi çift yansıyıp geri döner | `v·n >= 0` ise çarpmayı sayma, `SKIN` kadar itme |
| Köşede düz yüzey normali | mermi köşede yanlış yöne gider | köşe bölgesinde daire testi, normal = köşeden temas noktasına |
| Tank dönerken duvara girer | titreme, geçme | iterasyonlu MTV (en çok 4), yalnız normal bileşeni sil |
| Float32 kullanımı | uzun sekmede sapma | 64-bit alanlar |
| Kare süresine bağlı sonuç | farklı FPS'te farklı davranış | sabit adım + interpolasyon |
| Tick içi `Array.append`/yeni nesne | GC dalgalanması, kare düşmesi | havuz |
| Kozmetik RNG çekirdek RNG'sini tüketir | determinizm bozulur | ayrı RNG |
| Sonsuz döngü (çok sekme) | tick donar | döngü ≤ 8, kalan süre < 1e-9 çıkış, `diag++` |

## Bitmeden kontrol

- [ ] S-BUL-*, S-TNK-*, S-DET-* testleri yeşil
- [ ] `diag` sayacı testlerde 0
- [ ] P-TICK-1 bütçe içinde (ya da raporlandı)
- [ ] `PHYSICS.md` ile kod uyumlu
