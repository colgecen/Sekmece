---
name: godot-testing
description: GUT ile test yazarken ve çalıştırırken kullan. Başsız komutlar, tohumlu rastgelelik, fuzz, determinizm, performans testi ve test düzeni.
---

# Godot Test Rehberi (GUT 9)

## Çalıştırma

```bash
# hepsi (verify.sh bunu çağırır)
scripts/verify.sh full

# yalnız unit
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit

# tek dosya
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/sim/test_bullet.gd -gexit

# tek test
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/sim/test_bullet.gd -gunit_test_name=test_no_tunneling -gexit
```

İlk kez (ya da yeni varlık eklenince): `"$GODOT" --headless --path . --import`.
Çıkış kodunun başarısızlıkta ≠ 0 olduğunu T-002'de **bilerek bozuk test** ile doğrula, CI buna güvenir.

## Test yazma

```gdscript
extends GutTest

func test_bullet_never_tunnels_through_wall() -> void:
    var rng := Pcg32.new(12345)
    for i in 100000:
        var seed_value := rng.next_u32()
        # ... senaryo kur ...
        assert_true(ok, "seed=%d i=%d" % [seed_value, i])   # tohumu mesaja yaz
```

Kurallar:

- Dosya `tests/<katman>/test_<konu>.gd`. Fonksiyon `test_<davranış>` (ne olması gerektiğini anlatsın).
- **Rastgelelik tohumlu**, çekirdeğin `Pcg32`'si. Test `randf()` kullanmaz.
- Hata mesajında **tohum ve indeks** olsun: tekrar üretilebilirlik.
- Float: `assert_almost_eq(a, b, 1e-9)`. Toleransı gerekçelendir.
- Testler birbirinden bağımsız, sıra bağımlılığı yok, `user://` dosyalarını geçici klasörde (`user://test_tmp/`) yap ve sil.
- Çekirdek testleri **sahne ağacı gerektirmez** (başsız, hızlı). Sahne gerektiren test `tests/sim`'de ve sayısı az.
- Hata düzeltmesi **önce başarısız test** ile başlar.
- Beklenen değeri **koddan hesaplama**, bağımsız bir yoldan (elle, kapalı form, başka algoritma) üret.

## Fuzz ve özellik testleri

- Büyük döngüler (100 000 mermi) `tests/sim`'de, süre ≤ 60 sn olacak şekilde boyutlandır.
- Her fuzz: "değişmez" (invariant) tanımla (ör. mermi merkezi duvar içinde değil) ve her adımda denetle.
- Kenar durumları ayrıca elle yaz (tam köşe, teğet, sıfır uzunluk, sıfır hız).

## Determinizm testi

```gdscript
func test_same_seed_same_hash() -> void:
    var a := _run(seed, inputs, 10000)
    var b := _run(seed, inputs, 10000)
    for tick in range(0, 10000, 100):
        assert_eq(a[tick], b[tick], "tick=%d" % tick)
```

## Performans testi

- `tests/perf/`, `Time.get_ticks_usec()` ile ölç, ısınma 200 tick at, 2000 tick ölç, ortalama ve p99 raporla.
- Sonucu `tests/perf/results.json`'a yaz. Bütçe aşımı `assert` değil **uyarı**; ama fizik görevlerinde (T-027, T-101) blokaj.
- Karşılaştırmayı aynı makinede yap, "bu makinede" notunu ekle.

## Sık tuzaklar

| Tuzak | Çözüm |
|---|---|
| Test yeşil ama hiç çalışmadı (0 test) | GUT özeti "Tests: N" satırını kontrol et, N > 0 |
| Kararsız test | tohumu sabitle, zamana/çerçeveye bağlı davranışı kaldır |
| `await` ile çerçeve bekleme | çekirdeği doğrudan `step()` ile sür |
| Üretilen dosya depoyu kirletir | `user://test_tmp/` kullan |
| Başsızda `Input` yok | giriş çevirisini `InputFrame` seviyesinde test et |
