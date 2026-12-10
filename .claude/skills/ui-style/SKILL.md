---
name: ui-style
description: Herhangi bir arayüz ekranı/bileşeni yaparken kullan. Karanlık tema belirteçleri, yapay zeka klişesi yasakları, gezinti ve kabul listesi.
---

# Arayüz Stili

Kaynak: `docs/UI.md`. Hedef: orijinal TankTrouble'ın sade havası, biraz daha gelişmiş. Sade, hızlı, belirsizlik yok.

## Belirteçler (elle renk/boyut yazma, `src/ui/theme/tokens.gd`)

bg `#121417` · surface `#1A1D21` · surface_2 `#22262B` · border `#2E333A` · text `#E6E8EB` · text_muted `#8B929B` · accent `#5EA1FF` (tek vurgu) · win `#4ADE80` · lose `#F87171` · radius 4 px · aralık 8 px ızgara · çizgi 1 px · yazı Barlow Semi Condensed (400/600).

## Kesin yasaklar

Gradyan, parıltı, blur/cam, büyük gölge, mor-mavi "AI" paleti, emoji ve süs ikonu, 4 px üstü köşe yuvarlama, kart içinde kart, ortalanmış kahraman başlığı + açıklama paragrafı, doldurma metin, zıplayan/kayan/ölçeklenen animasyon (yalnız ≤ 120 ms opaklık), birden çok yazı tipi, simge-yalnız belirsiz düğme.

## Nasıl kurulur

- Menüler **sola hizalı liste**; seçili satırda solda 3 px `accent` çubuk.
- Ana düğme `accent` dolgu, diğerleri `surface_2` + 1 px çizgi. Odakta 2 px `accent` çerçeve.
- Her ekran **üç girdi cihazıyla** tam çalışır: klavye (↑↓←→ Enter Esc), gamepad (D-pad, A, B), fare.
- Metinler kısa, doğrudan, fiil odaklı. Büyük harf yalnız ZAFER/YENİLGİ.
- Tüm metinler `tr()` anahtarı (skill `i18n-tr-en`).
- Düzeni 1280x720'de tasarla; `canvas_items` + `keep` ile ölçeklenir.
- Boş/hata durumu da tasarlanır (ör. gamepad yok, ayar dosyası bozuk).

## Bileşen kısa notları

- **Sayı çarkı:** 4 hane 0001-1000, ▲ üst ▼ alt, basılı tutunca tekrar, tekerlek, rakam tuşu; mantık saf sınıfta.
- **Maç sonu:** sol sütun her zaman Oyuncu 1, üstte ZAFER/YENİLGİ, ≤ 100 ms kararma, bekleme yok.
- **Renk seçici:** 12 kare + özel, seçili karede 2 px beyaz çerçeve.

## Bitmeden kontrol (ekran görüntüsü ekle)

- [ ] Yasaklardan hiçbiri yok
- [ ] Yalnız belirteçler kullanıldı (grep ile elle renk yok)
- [ ] Klavye + gamepad + fare, odak görünür
- [ ] TR ve EN en uzun metinle taşmıyor
- [ ] 1280x720 ve 1920x1080 ekran görüntüsü
- [ ] Kare süresi katkısı ≤ 1 ms
- [ ] Metin kontrastı AA (4.5:1)
