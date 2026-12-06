---
name: i18n-tr-en
description: Kullanıcıya görünen metin eklerken veya değiştirirken kullan. Türkçe/İngilizce çeviri tablosu, otomatik dil seçimi, anahtar adlandırma ve testler.
---

# Türkçe / İngilizce

## Kural

Kullanıcıya görünen **hiçbir metin koda gömülmez**. Hepsi `locale/translations.csv` anahtarıdır ve koda `tr("anahtar")` ile girer.

## Dosya

`locale/translations.csv`, UTF-8, ilk satır `keys,en,tr`. Virgül/satır sonu içeren değerler çift tırnakla. Her satırın üç sütunu da dolu olmalı (boş çeviri yok).

## Anahtar adlandırma

`<alan>.<anlam>`: `menu.play`, `setup.rounds`, `end.victory`, `weapon.laser`, `settings.language`. Küçük harf, nokta ve alt çizgi. Yeniden adlandırmak çeviriyi kırar: anahtar eklemek serbest, değiştirmek **ayrı commit** ve kod taraması gerektirir.

## Dil seçimi

```
ayar == "tr"          → tr
ayar == "en"          → en
ayar == "auto" (varsayılan):
    OS.get_locale_language() == "tr" → tr
    diğer her şey (boş dahil)        → en
```

`tr_TR`, `tr_CY` vb. `tr` sayılır (dil kodu ilk iki harf). Seçim açılışta uygulanır, Ayarlar > Dil'den anında değişir ve `settings.json`'a yazılır. Menüde dil adları **kendi dillerinde** durur: `Otomatik / Automatic`, `Türkçe`, `English`.

## Metin yazarken

- Türkçe: doğal, kısa, emir kipi ("Başlat", "Tekrar Oyna"). İngilizce de aynı kısalıkta ("Start", "Play Again").
- Büyük harf yalnız ZAFER/YENİLGİ (VICTORY/DEFEAT). Türkçe büyük harfte **İ/I** farkına dikkat: `YENİLGİ` (İ), `ZAFER`. Kodla `to_upper()` kullanma, büyük harfi çeviri dosyasında yaz.
- Sayı ve birim: yer tutucular `%d`, `%s`: `tr("hud.round") % n`. Cümleyi parçalara bölüp birleştirme (dil sırası farklıdır).
- Uzunluk: çeviri 30'dan çok uzarsa arayüzde taşma testi yap (Türkçe genelde İngilizceden %15-30 uzundur).
- Tuş adları ve oyuncu adları ("Oyuncu 1", "Bot 2") `tr()` ile biçimlenir.

## Kontrol listesi (metin içeren her görev)

- [ ] Yeni anahtarlar CSV'de hem `en` hem `tr` dolu
- [ ] Koda gömülü metin yok (grep: tırnak içinde Latin harfli kullanıcı metni)
- [ ] U-I18N-1 (tam anahtar), U-I18N-2 (dil seçimi) yeşil
- [ ] Hem Türkçe hem İngilizce ekran görüntüsünde taşma/kesilme yok
- [ ] Yazı tipi Türkçe karakterleri (`ğ ş ı İ ö ü ç`) çiziyor
