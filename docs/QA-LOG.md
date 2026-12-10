# QA günlüğü

`TESTING.md` §4 listesinin durumu. İşaretli maddeler gerçekten denenmiştir; **elle** denenmemiş olanlar işaretlenmez, yanında otomatik olarak neyin kapsandığı yazar. Son güncelleme: 2026-12-10.

| Madde | Durum | Not |
|---|---|---|
| 60 / 144 / 240 Hz akıcılık, tam ekran | [ ] | Elle denenmedi. |
| Windows 10/11 açılış | [ ] | Gerçek Windows'ta denenmedi. Wine altında motor başlıyor, çıkışı doğrulanamadı. |
| 2 Linux dağıtımı, `.AppImage` çift tık | [ ] | Ubuntu 20.04 ve 24.04 container'larında başsız açıldı; Fedora masaüstünde terminalden pencereli açıldı. Çift tık denenmedi. |
| Aynı klavyede 4 oyuncu (tuş hayaletleme) | [ ] | Donanıma bağlı, elle. |
| Xbox / PlayStation kolu | [ ] | Gerçek kol denenmedi; tak-çıkar ve duraklatma birim testli. |
| Yön modunun hissi | [ ] | Elle. |
| Fare modu | [ ] | Birim testli, elle denenmedi. |
| Tuş atama | [ ] | Çakışma, değiş tokuş, sıfırlama ve kalıcılık birim testli. |
| TR / EN dil seçimi, metin taşması | [ ] | Birim testli; ekran görüntüleri 1280x720 ve 1920x1080'de gözden geçirildi. |
| Tur çarkı sınırları, 6x4 ve 40x22 harita | [ ] | Çark ve harita üretimi birim testli. |
| Bot sayısı 0-7, üç zorluk | [ ] | `scripts/verify.sh fuzz` bot turnuvası; elle izlenmedi. |
| Maç sonu ZAFER / YENİLGİ | [ ] | Birim testli, ekran görüntüsü gözden geçirildi. |
| Ana ekran istatistikleri | [ ] | Birim testli. |
| Bozuk `settings.json` | [ ] | Birim testli: çökmüyor, `.bak` alınıyor. |
| Son Turu İzle | [ ] | Birim testli: durum özeti birebir aynı. |
| 2560x1440 ve 21:9 | [ ] | Bakılmadı. |
| Silahların her biri en az 3 kez | [ ] | Birim testli, elle denenmedi. |
| 30 dakika oyun, bellek büyümüyor | [x] | `tools/soak.gd -- 30 chaos`, 8 tank, başsız: nesne +0.03/dk, düğüm 0/dk, bellek +4.7 KB/dk, yetim düğüm 0. |

## Bulgular

| Bulgu | Durum |
|---|---|
| "Ayakta iki tank kalınca bazen tur bitiyor" (geliştirici) | Yeniden üretilemedi: 4 kural seti, 1-7 bot, 640 turda hiçbir tur iki tank ayaktayken bitmedi ve tank görünümleri gerçek durumla uyuştu. Tekrar görülürse harita kodu ve kural seti not edilmeli. |
| Mermi koyu zeminde zor seçiliyor, vuruş "işlemiyor" gibi | Düzeltildi (`f3fd1a8`): mermi dolu çiziliyor, kalkan belirgin. |
