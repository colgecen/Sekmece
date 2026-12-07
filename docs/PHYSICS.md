# Fizik Çekirdeği

Konum: `src/core/`. Hedef: **hızlı, kesin, deterministik.** Motorun fiziğini (`CharacterBody2D`, `move_and_collide`) kullanmıyoruz: tünelleme, köşe takılması ve sapma üretirler.

Birim: **hücre (c)**. Bir hücre = 1.0. Piksel yalnızca çizimde (`cell_px`) vardır. Zaman: saniye. Açı: radyan (çekirdek içinde), arayüzde derece.

## 1. Sayısal kurallar

- Her sayı **64-bit `float`**. `Vector2` (32-bit) çekirdekte yok. Konumlar `x: float`, `y: float` alanları ya da `PackedFloat64Array`.
- `EPS = 1e-9` temas toleransı. `SKIN = 1e-6c` itme payı.
- Rastgelelik yalnızca `Pcg32(seed)` ile. Global `randf()` yasak.
- Her şey tek bir `Simulation` nesnesinde. `Simulation.step()` dışında durum değişmez.

## 2. Sabit adım ve interpolasyon

```
TICK_HZ = 120 ; DT = 1/120
çizim her karede:
    acc += min(frame_dt, 8 * DT)        # sarmal engeli: kare başına en çok 8 adım
    while acc >= DT:  sim.step(inputs); acc -= DT
    alpha = acc / DT
    görünüm = lerp(önceki_durum, şimdiki_durum, alpha)
```

- `Input.use_accumulated_input = false` (düşük gecikme).
- Her tank/mermi `prev_x/prev_y/prev_angle` tutar (tick başında kopyalanır).
- Ağır çekim: `time_scale` yalnız `acc` birikimini ölçekler, DT sabit kalır (determinizm bozulmaz).

## 3. Tick sırası

1. Girdileri oku (`InputFrame` dizisi, oyuncu başına).
2. Bot kararları (yalnız kendi düşünme tick'lerinde, bkz. BOTS).
3. Önceki durumları kaydet.
4. Tank güncelle: dönüş, hız, entegrasyon.
5. Tank-duvar çözümü (§5), sonra tank-tank çözümü (§6).
6. Ateş isteklerini işle (§8): yeni mermiler oluşur.
7. Mermiler/füzeler: süpürmeli entegrasyon, sekme, vurma (§4, §7).
8. Silah kutuları, zamanlayıcılar (kalkan, ömür).
9. Tur durumu: canlı sayısı, bitiş koşulu.
10. Olay kuyruğu (ölüm, sekme, atış) → ses/efekt katmanı için. Çekirdek bunları **üretir**, tüketmez.

## 4. Mermi: süpürmeli daire - dikdörtgen

Duvarlar eksen hizalı dikdörtgenlerdir: kalınlık `T = 0.07c`, uçlar kare. Mermi yarıçapı `r`. Doğru-daire kesişimi şuna indirgenir:

> Duvar dikdörtgenini her yönde `r` kadar şişir (köşeleri yarıçapı `r` olan yuvarlak). Mermi merkezinin **ışını** bu şişirilmiş şekille kesiştirilir.

Algoritma (bir mermi, kalan süre `t_left`):

```
loop (en çok 8 tekrar):
    d = v * t_left
    ışın = (p, d)
    adaylar = süpürülen dairenin sınır kutusunun değdiği hücrelerdeki duvarlar
    en erken çarpışma = None
    for w in adaylar:
        (t, n) = sweep_circle_aabb(p, d, r, w)     # t in [0,1], n birim normal
        if t is not None and v·n < 0 and t < en_erken.t: en_erken = (t, n)
    for tank in tanklar:                            # bkz. §7
        ...
    if en_erken is None: p += d; break
    p += d * en_erken.t
    if hedef tank: öldür, mermiyi sil, break
    v = v - 2 (v·n) n                               # yansıma, hız büyüklüğü korunur
    p += n * SKIN
    t_left *= (1 - en_erken.t)
```

`sweep_circle_aabb(p, d, r, rect)`:

1. `rect`'i `r` kadar genişlet → `R`.
2. Işın-`R` (slab yöntemi) → giriş zamanı `t` ve giriş yüzü. Işın `R`'nin içinde başlıyorsa (`p` zaten temasta) `t = 0`, normal = en yakın yüz.
3. Çarpma noktası `q = p + d*t`. `q` şişmiş şeklin **düz kenar bölgesindeyse** (köşe bölgesi dışında) normal = o yüzün normali.
4. `q` **köşe bölgesindeyse** (hem x hem y orijinal rect dışında): köşe noktası `C` ile ışının, yarıçapı `r` olan daireyi kesişimini çöz (ikinci derece). Normal = `normalize(q' - C)`. Kesişim yoksa ışın köşeyi sıyırıyor, çarpma yok.
5. `v·n >= 0` ise (uzaklaşıyor) çarpma sayma (yeniden çarpmayı önler).

Garantiler (testle doğrulanır, `TESTING.md`):

- Hiçbir mermi merkezi, hiçbir tick sonunda, duvar dikdörtgenine `r - 1e-6` içeri giremez.
- Yansıma sonrası hız büyüklüğü değişmez (`|v|` göreli hata < 1e-12, 10 000 sekmede < 1e-9).
- Tam köşeye çarpma, iki duvarın birleştiği "T" ve "L" noktaları, 90° dar koridor sekmeleri takılmaz, sızmaz.
- Çok küçük kalan süre (`t_left < 1e-9`) döngüyü bitirir (sonsuz döngü yok). Döngü 8 tekrarı aşarsa mermi o tick'te durur ve `diag` sayacı artar (testte 0 olmalı).

Duvar verisi: harita üretiminden sonra duvarlar **birleştirilir** (aynı doğrultuda bitişik parçalar tek dikdörtgen) ve hücre ızgarasına dizilir (`cell → [duvar indeksleri]`).

Aday seçimi (DDA yerine): süpürülen dairenin sınır kutusu `[min(p, p+d) - r, max(p, p+d) + r]` hangi hücrelere değiyorsa onların duvarlarına bakılır. Tick başına yol bir hücreden çok küçük olduğundan bu en çok birkaç hücredir; uzun adımda da doğrudur (DDA hücrelerinin üst kümesi). Kutusu duvar kutusuyla kesişmeyen aday elenir.

Hızlı yol: tüm duvar geometrisi ızgara çizgilerinden en çok `T/2` uzaktadır. Sınır kutusu hem x hem y'de bir hücrenin `(k + T/2, k + 1 - T/2)` iç bölgesindeyse hiçbir duvar testi yapılmaz.

## 5. Tank - duvar

Tank gövdesi: döndürülmüş dikdörtgen (OBB) `L x W = 0.40 x 0.28 c`, merkezde. Namlu çarpışmaya katılmaz.

```
hız hesabı → yeni konum ve açı (önceden hesaplanmış)
tekrarla en çok 4 kez:
    yakın duvarlar (tank AABB'si ile süzülmüş) içinde MTV'si EN BÜYÜK çakışmayı bul
    yoksa çık
    konum += MTV            # normal bileşen silinir, teğet bileşen kalır = kayma
hâlâ çakışma varsa tank tick başı pozuna döner (asla gömülü kalmaz)
```

Neden "en büyük": dik bir duvarın kare ucu, düz duvarın yüzüyle aynı hizada biter. Duvarlar sırayla itilirse tank bu iç kenara takılır (hayalet çarpışma). Aynı yüzde düz duvarın itmesi her zaman en az o uç kadar büyüktür, önce o uygulanınca uçla çakışma kalmaz.

- SAT, 4 eksen (OBB 2 + AABB 2). MTV = en küçük penetrasyonlu eksen.
- Kayma doğal çıkar: normal bileşeni silinir, teğet bileşen korunur.
- Dönüş sırasında (yerinde dönüş) köşe duvara girerse MTV tankı geri iter. Dönüş tick'i başına en çok 200°/120 = 1.67° olduğundan itme çok küçüktür, ince duvardan karşıya geçme mümkün değil (penetrasyon << `T`).
- Köşede takılma testi: tankı duvar köşesine çapraz sürerek 2 sn ilerlet, hızın en az %50'si korunmalı.

## 6. Tank - tank

- İki OBB için SAT. Çakışmada MTV **yarı yarıya** paylaştırılır (kütleler eşit). Bir tank duvara bitişikse tüm itme diğerine gider (duvar çözümü sonra tekrar çalışır).
- Tanklar birbirinden geçemez. Sıkışma durumunda (iki tank + duvar) tur sınırında çözülemezse ilgili tanklar o tick hareketsiz kalır, kimse duvara gömülmez.
- Tur sınırı **64**'tür, ayrışınca erken çıkılır. Zincirde (bir tank iki tankı iterken) her tur bindirme yalnız bir kesir azalır; 4 tur yetmez ve zincir donar. `1e-6 c` altındaki bindirme temas sayılır.

## 7. Mermi - tank

Tank, mermi süpürmesinde **dinamik hedeftir**:

- Mermi hareketi tankın **yerel çerçevesinde** (tankın tick başı pozu) ele alınır, bağıl hareket = `d_mermi - d_tank`.
- Yerel çerçevede tank bir AABB'dir (`L x W`) → §4'teki `sweep_circle_aabb` aynı kodla kullanılır, ama sonuç **sekme değil ölüm**.
- Aynı mermi için duvar ve tank çarpışmalarından **en erken `t`** olan işlenir.
- **Kendini vurma gecikmesi:** mermi doğduktan `self_hit_grace = 0.1 sn` boyunca sahibine çarpmaz. Sonrasında sahibi dahil herkes vurulur.
- Kalkan açıkken tank vurulmaz; mermi kalkandan **yansır** (normal = merkezden mermiye doğru).
  - Halka yarıçapı `weapons.shield.radius`. Yalnız halkaya doğru giden mermi yansır; konumu itilmez.
  - Mermi ya da füze **tick başına en çok bir kez** kalkandan yansır: halka duvara taşabildiği için aksi halde mermi ikisi arasında aynı noktada sıkışırdı.
- Mermi-mermi çarpışması yoktur (orijinaldeki gibi iç içe geçerler).

## 8. Ateş kuralları

- `max_per_tank = 5`: sahibi olarak yaşayan mermi sayısı. Dolu ise ateş yok (ses/efekt yok).
- `fire_interval = 0.25 sn`: iki atış arası en az. Tuş basılı tutulursa `auto_fire` ayarı kapalıysa tek atış (kenar tetikli).
- Mermi doğuşu: namlu ucu `muzzle = tank.pos + R(turret_angle) * (0.30, 0)`.
- **Duvar içinde doğuş koruması:** merkezden `muzzle`'a mermi yarıçaplı daire süpürülür (nokta ışını merkezi duvar yüzeyine koyardı). Duvara çarparsa mermi **temas noktasında** doğar ve o duvardan hemen yansır (tank duvara dayalıyken ateş edince mermi duvarın ötesine geçmez). Önce bir tanka (sahibi hariç) çarparsa o tank vurulur, mermi oluşmaz ama atış sayılır.
- Mermi ömrü `lifetime = 10 sn`; dolunca sessizce kaybolur ve slot boşalır.

## 9. Silahlar ve füzeler

Aynı süpürme çekirdeğini kullanır, ayrıntılar `WEAPONS.md`:
- Frag parçacıkları, makineli tüfek mermileri: normal mermi, farklı hız/yarıçap/ömür, **5 mermi sınırına dahil değil**.
- Güdümlü/uzaktan füze: hız vektörünün yönü sınırlı dönüş hızıyla değişir, sekme aynı.
- Lazer: ışın izleme (en çok 4 parça), anlık; sahibi dahil herkes etkilenir.

## 10. Tank girdi çevirisi

`InputFrame` → tank hedefleri: bkz. `CONTROLS.md`. Çekirdek yalnızca `InputFrame` bilir (bit maskesi + isteğe bağlı nişan açısı), klavye/fare/gamepad bilmez.

## 11. Determinizm

- `hash(state)` tanımı: tank/mermi konum, açı, hız, kalan süre, RNG durumu → 64-bit FNV-1a (`Simulation.state_hash()`).
- Test: aynı seed + aynı girdi dizisi ile 10 000 tick iki kez çalıştır → her 100 tick'te hash eşit.
- Replay bu özelliğe dayanır. Replay dosyası sürüm numarası taşır; farklı derleme sürümünde "uyumsuz" uyarısı verir.

## 12. Performans kuralları

- Tick içinde `Array.append`, `Dictionary` oluşturma, yeni `RefCounted` yok. Mermiler önceden ayrılmış havuzdan alınır.
- Mermiler parça-parça (struct-of-arrays) tutulabilir: `PackedFloat64Array` x, y, vx, vy ... Karar T-027'deki ölçüme göre.
- Fonksiyon çağrısı GDScript'te pahalıdır: sıcak yolda (`sweep_circle_aabb`) küçük fonksiyonlara bölme, satır içi yaz.
- Bütçe aşılırsa plan: `src/core` GDExtension'a (C++/godot-cpp) taşınır. Arayüz (`Simulation` API'si) o yüzden dar tutulur. Bkz. `ARCHITECTURE.md` R1.

## 13. Bilinen tuzaklar

- **Tünelleme:** hızlı mermi ince duvarı atlar → süpürme zorunlu, "her tick konum testi" yetmez.
- **Çift çarpma:** yansıdıktan sonra aynı duvara `t=0`'da tekrar çarpmak → `v·n >= 0` kontrolü + `SKIN`.
- **Köşe:** düz yüzey mantığı köşede yanlış normal verir → köşe bölgesi ayrı daire testi (§4 adım 4).
- **Float32:** `Vector2` kullanmak sekme sayısı arttıkça sapma biriktirir.
- **Ağır çekim:** DT'yi değiştirmek sonuçları değiştirir → yalnız birikimi ölçekle.
