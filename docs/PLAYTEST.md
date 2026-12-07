# Oynama Notları (T-039)

Faz 3 sonu elle deneme. **"Senin notun" sütunu boşsa o madde henüz denenmemiştir.**

## Nasıl açılır

Depo klasöründe `godot --path .` ana menüyü açar: **Oyna** → maç ayarları → **Başlat**. Oyunda **Esc** duraklatır, **F3** bilgi ekranı, **F11** tam ekran. Tuş atama, oyun kolu, dil ve görüntü ayarları **Ayarlar** ekranındadır.

Menüyü atlayıp doğrudan maça girmek için:

```bash
godot --path . -- --players=2 --modes=direction,direction
godot --path . -- --modes=mouse,classic --seed=7K3M9QX2 --target=5
```

| Oyuncu | Hareket | Ateş |
|---|---|---|
| 1 | W A S D | Q (fare modunda sol tık) |
| 2 | Yön tuşları | Sağ Shift |
| 3 | I J K L | O |
| 4 | Numpad 8 4 5 6 | Numpad 0 |

**Oyun kolu:** takınca kendiliğinden atanır (2 oyuncu 1 kol: 2. oyuncuya). Sol çubuk / D-pad hareket, A ya da sağ tetik ateş, fare modunda sağ çubuk nişan, Start duraklatır; menülerde D-pad, A, B.

## Bakılacaklar

| Konu | Soru | Senin notun |
|---|---|---|
| Tank hızı | 1.5 ileri / 1.0 geri hücre/sn: yavaş mı, hızlı mı? | |
| Dönüş (klasik) | 200 derece/sn rahat mı? | |
| Yön modu | Anında dönüş iyi mi? Duvar dibindeki küçük kayma rahatsız ediyor mu? | |
| Mermi | 3.5 hücre/sn, 10 sn ömür, 5 mermi: nasıl? | |
| Mermi görünürlüğü | Koyu zeminde mermiler yeterince seçiliyor mu? | |
| Sekme | Beklediğin gibi sekiyor mu, tuhaf bir an oldu mu? | |
| Duvar ucu | Uca burun burnuna çarpınca durması kötü hissettiriyor mu? | |
| Tur sonu | 1 sn ağır çekim uzun mu, kısa mı? | |
| Akıcılık | Takılma görüyor musun? Pencerede ve tam ekranda (F11) | |
| 4 oyuncu tek klavye | Hangi tuşlar birlikte algılanmıyor? | |
| Menüler | Kaybolduğun ya da ne yapacağını bilemediğin bir an oldu mu? | |
| Oyun kolu | Takınca algılandı mı? Çıkarınca durdu mu? 3 modda eşleme doğru mu? (gerçek kolla hiç denenmedi) | |

Sayı değişikliği isteği `data/balance.json` üzerinden ayrı `fix(config)` commit'i olur.

## Otomatik ölçümler (2026-12-07, i7-4700HQ + Intel HD 4600, Godot 4.7.2 debug)

- 10 dakikalık rastgele girdili oyun (4 oyuncu, 76 tur, 3 maç): hata yok, nesne ve düğüm sayısı sabit, bellek ~29 MB.
- Pencereli, 60 Hz: oyun mantığı + görünüm medyan 0.37 ms (p99 1.6 ms); çizim CPU/GPU medyan 1.3 ms (p99 ~6 ms).
- Dikey senkron **açıkken** 839 karenin 26'sı atlandı (25 ms üstü aralık); **kapalıyken** 0. Oyunun kendi süresi bunu açıklamıyor; nedeni kanıtlanmadı (pencere derleyicisi olabilir). Tam ekranda ve gözle doğrulanmalı.
- 144 / 240 Hz ekranda denenmedi.
