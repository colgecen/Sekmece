# Botlar (Yapay Zeka)

Konum: `src/bots/`. Botlar insanlarla **aynı** `InputFrame` arayüzünü kullanır. Hile yok: çekirdeğin gizli durumuna değil, insanın görebileceği duruma (tüm harita, tüm tank/mermi konumları) bakar. Şans/hata, zorluk profiliyle verilir.

Botlar **klasik kontrolü** kullanır (dön, ileri, geri, ateş): kule gövdeye bağlıdır, nişan almak için dönmek zorundadır.

## 1. Zorluk profilleri (`data/balance.json` → `bots`)

| Parametre | Kolay | Normal | Zor |
|---|---|---|---|
| Tepki süresi (sn) | 0.45 | 0.25 | 0.12 |
| Nişan hatası σ (derece) | 8 | 4 | 1.5 |
| Atış simülasyonu sekme sayısı | 1 | 2 | 3 |
| Kaçınma ufku (sn) | 0.5 | 1.0 | 1.5 |
| Düşünme hızı (Hz) | 10 | 20 | 30 |
| Havada en çok kendi mermisi | 2 | 3 | 3 |
| Hedefin önüne nişan (0-1) | 0 | 0.5 | 1 |
| Kendine dönüş denetimi (sn) | 0.6 | 2.0 | 4.0 |
| Kesişimde duraksama olasılığı | 0.4 | 0.2 | 0.1 |
| Başkasının mermisinden kaçmaya çalışma olasılığı | 0.2 | 0.5 | 0.97 |
| Silah kullanımı | basit | normal | gelişmiş |

## 2. Karar döngüsü (her düşünme tick'inde)

0. **Kutular:** silahsız bot, yol uzaklığı 5 hücre içindeki silah kutusuna yürür; atış çözümü varsa önce ateş eder.
1. **Tehdit değerlendirme:** yakındaki her mermiyi (sahibi fark etmez, kendi mermisi dahil) kaçınma ufku boyunca, **çekirdeğin sekme çözücüsünü** kullanarak ileri simüle et. Botun gövde kutusunu keserse tehdit.
2. **Kaçınma:** botun o an niyet ettiği hareket vurulacaksa, klasik kontrolün 9 hareketinden (bekle, ileri, geri, dönerek ileri/geri, yerinde dönüş) en geç vurulanı seç (kısa ileri benzetim, duvar dahil). Mermi yolları bir kez hesaplanıp botlar arasında paylaşılır (`BulletForecast`). Başkasının mermisini fark etmek tepki süresinin yarısı kadar sürer. Tehdit yoksa 3'e geç.
3. **Saldırı:** en yakın rakibi seç (yol uzaklığı). Doğrudan ya da 1-3 sekmeli bir atış yolu var mı, her açıyı tara (örn. 5°'lik adımlarla, yalnız yönelebildiği açılar), yol rakibi vuruyorsa **ve botu vurmuyorsa** nişan al (eldeki çözüm her düşünmede doğrulanır; yeni çözüm iki düşünmede bir, doğrudan açı ve taramadan `rays_per_think` açıyla aranır: tarama tick'lere yayılır) ve ateş et (tepki süresi + hata uygulanır). Atış simülasyonu mermi ömrünü de hesaba katar.
4. **Konumlanma:** atış yoksa rakibe yaklaş: akış alanı (BFS) ile bir sonraki hücreye git, ama **koridor kesişimlerinde** durup köşe kolla: rastgele küçük duraksama.
5. **Silah:** Kalkan alınınca kendiliğinden başlar. Güdümlü hemen atılır. Frag atış yolu varsa atılır, rakibin yanındayken (ve kendinden uzakken) patlatılır. Lazerde nişan açılır, gövdenin açısı rakibi bulup kendine uğramayınca bırakılır. Makineli yolu yakın rakibe boşaltılır. RC'yi yalnız Zor yönetir (tehdit yokken); diğerleri kör atıp patlatır.
6. **Kendini vurma kontrolü:** her atıştan önce, simüle edilen mermi yolu botun kendini vurma süresi dolmadan botun gövdesine dönüyorsa atış iptal (Kolay'da bu kontrol gevşek, hata yapabilir).
7. **Donmama:** yalnız arada duvar yoksa rakibin dibinde beklenir; atılamayan ya da tutturulamayan nişandan sonra bir süre yürünür; yaklaşık 4 sn ne yürüyen ne ateş eden bot yer değiştirir. En az 2 sn'dir duran rakibe, vuracağı kesin atış geri dönüş denetimine takılmaz (mermi rakipte biter).

## 3. Performans

- Bot başına düşünme tick'leri **dağıtılır** (offset), hepsi aynı tick'te düşünmez.
- Atış taraması en çok 72 açı x sekme simülasyonu (`BulletTracer`). İki yolu vardır: `advance_ticks` çekirdek çözücünün kendisidir (bit bit aynı); `leg` aynı duvar süpürmesini tick atmadan düz parçalarla yapar ve botların baktığı ilk sekmelerde aynıdır (köşe sekmeleri kaotik olduğundan onlarca sekme sonra ayrışabilir).
- Bütçe: 7 bot, her düşünme tick'i toplam **≤ 1 ms** (bench ile doğrulanır). Aşarsa açı adımı büyütülür, `think_hz` düşürülür, **zorluk profili değişmez**.
- Botlar deterministiktir (aynı seed + girdi = aynı davranış), `Pcg32` kullanırlar, replay'de bot girdileri de kayıttan oynanır.

## 4. Testler

- `BulletTracer`, çekirdek mermi çözücüsüyle **aynı** sonucu verir (1000 rastgele atış: bitiş noktaları ve sekme sayıları eşit).
- Bot, hareketsiz bir rakibe kapalı koridorda en geç 10 sn içinde isabet eder (Normal).
- Bot kendi mermisiyle ölme oranı: Zor için < %2, Normal < %6 (1000 tur botlar arası).
- Bot-bot turnuvası (T-075, `scripts/verify.sh fuzz`): 1000 tur, çökme yok, tur süresi ortalaması makul (< 40 sn), **Zor, Kolay'a karşı ≥ %70 kazanır**, Normal Kolay'a karşı ≥ %55.
- Hiçbir bot 5 sn'den uzun süre duvara itilmiş "takılı" kalmaz (takılma dedektörü).
