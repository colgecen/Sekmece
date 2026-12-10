# Silahlar ve Silah Kutuları

Sayılar `data/balance.json` → `weapons`. Tank **bir silah** taşır. Kutu alınca eski silah **değişir**. Silah kullanılınca (tek atış/bitiş) tank normal mermiye döner. Silah özel ateşi **normal 5 mermi sınırına dahil değildir**, ama aynı anda en çok **2 özel silah nesnesi** tank başına yaşar.

## 1. Silah kutuları

- **Her elde çıkmaz:** kutulu eller arasında rastgele 4-7 el vardır (Kaos ve Antrenman: her el). Kutulu elde ilk kutu 3. saniyede gelir.
- Boş bir hücre merkezinde belirir (tanklara ≥ 2 hücre uzak, başka kutuya ≥ 3 hücre).
- **Geride kalana yardım:** ikiden çok tank ayaktayken kutu maç skoru en düşük tankın, iki tank kalınca üstüne en çok rakip mermisi gelenin (yarıçap 2c; eşitse düşük skorlunun) yakınında doğar: yol uzaklığı 2-4 hücre ve her rakibe daha uzak. Uygun hücre yoksa rastgele.
- Sıklık: kutulu elde ortalama **5 ± 2 sn**'de bir yeni kutu, haritada en çok **3** kutu. Sıklık ayarı: Seyrek (x1.6 aralık), Normal, Sık (x0.6 aralık). "Sadece Mermi" setinde kapalı.
- Kutu ömrü 20 sn, dolunca kaybolur. Alınca silah rastgele seçilir (eşit olasılık, ardışık aynı silah olmaz).
- Kutu hitbox'ı: daire 0.18c. Tank gövdesi dokununca alınır.
- Görünüm: düz kare kutu, ortasında silahın **basit ikonu yok**, bunun yerine kutu rengi sabit (`text_muted`) ve alındığında tankın yakınında, mermi olmayan yanında silah adı büyük yazıyla 1.2 sn görünür ve son 0.4 sn'de solar; içi silaha özel renkte, kenarı koyu temada beyaz, açık temada siyahtır. (Oyuncu neyi aldığını bilir, sürpriz kutu hissi korunur.)
- Rastgelelik çekirdek RNG'siyle (determinist).

## 2. Silahlar

### 2.1 Lazer
- Elindeyken **ateş tuşu basılı**: tanktan çıkan ince bir hedef çizgisi, **3 sekmeye** kadar yolu gösterir (soluk renk).
- Tuş **bırakılınca** ışın anında atılır: en çok 4 parça (3 sekme), ışık hızında. Yoldaki **herkesi** (sahibi dahil) öldürür. Işın 0.2 sn görünür kalır.
- Tek atış. Kalkanlı tank ışını **yansıtır**.
- Işın-duvar kesişimi çekirdekte (PHYSICS §9), sekme yansıması mermiyle aynı.

### 2.2 Frag Bombası
- Yavaş bomba mermisi (hız x0.8, yarıçap 0.06c). **Ateş tuşuna tekrar basınca** ya da **ilk duvara çarpınca** ya da **3 sn sonra** patlar.
- Patlamada **16 parçacık** eşit açıyla saçılır (hafif rastgele), hız 4.0 c/sn, ömür 2.5 sn, yarıçap 0.03c, normal mermi gibi **seker** ve herkesi vurur (sahibi dahil, 0.1 sn tolerans).
- Bomba mermisinin kendisi tank vurursa o tank ölür ve yine patlar.

### 2.3 Makineli Tüfek (Gatling)
- Ateş tuşu **basılı tutulurken** saniyede 12 mermi, toplam **24 mermi** (2 sn).
- Her mermi ±4° rastgele sapma, hız 4.0 c/sn, ömür 3 sn, yarıçap 0.03c, seker.
- Atış sırasında tank **yavaşlar** (hız x0.6). Tuş bırakılırsa kalan mermiler boşa gitmez, tekrar basınca devam (silah mermiler bitince biter).

### 2.4 Güdümlü Füze
- Hız 2.8 c/sn, dönüş hızı 180°/sn, ömür 6 sn, yarıçap 0.05c.
- Hedef: sahibine **en yakın canlı rakip** (labirent yoluyla, kuş uçuşu değil). Hedefe giden yol **akış alanı** (BFS, hücre ızgarası) ile bulunur, füze her tick'te bir sonraki hücre merkezine doğru yönelir. Hedef hücrede doğrudan hedefe yönelir.
- Duvara **çarparsa seker** ama yön düzeltmesi sürer. Sahibini de vurabilir (0.5 sn gecikmeyle).
- Hedef her 6 tick'te bir yeniden seçilir. Akış alanı hedef tank başına bir tanedir, füzeler paylaşır ve yalnız hedef hücre değiştirince yeniden hesaplanır (yeniden kullanılan tampon).
- Rakip yoksa (antrenman) düz gider.

### 2.5 Uzaktan Kumandalı (RC) Füze
- Ateşlenince tank **donar** (hareket yok, dönüş yok), ekran dönmez ama füzenin etrafında hafif bir vurgu halkası.
- Füze hız 2.5 c/sn, dönüş hızı 220°/sn, ömür 8 sn. Oyuncu **sol/sağ** (klasik) ya da **dört yön** (yön/fare modu) ile yönlendirir: yön modunda hedef açıya doğru döner (dönüş hızı sınırlı).
- Ateş tuşuna tekrar basınca füze patlar (yalnız etrafında küçük yarıçap 0.15c ölüm alanı). Patlama duvarın arkasına geçmez.
- Tank donukken **savunmasızdır**: bu bedeli.

### 2.6 Kalkan
- Anında etkin, süre **4 sn** (son 1 sn yanıp söner).
- Kalkanlı tank vurulmaz, mermi/ışın kalkandan **yansır**.
- Silah yerine geçer, ateş tuşu normal mermi atar (kalkan arka planda sürer).

### 2.7 Matkap
- Anında etkin, süre **6 sn**; kalkan gibi elde tutulmaz, ateş tuşu normal mermi atar.
- Namlu ucunda mermi kalınlığında, 0.7c boyunda bir çubuk çıkar (tank merkezinden 0.3c ileride başlar). Çubuk **duvarları yok sayar**.
- Dönerken süpürdüğü yaydaki ilk rakip ölür ve matkap **biter**: bir matkap en çok 1 tank öldürür. Anında dönüşte aradaki yay da taranır.
- Sahibine zarar vermez; kalkanlı rakibi öldürmez.
- Duvarlarda delik izi görünür; duvar gerçekte sağlamdır, mermiler yine seker.

## 3. Kurallar özeti

| Silah | Ateş tuşu | Sınır | Bedel |
|---|---|---|---|
| Lazer | bas-tut: nişan, bırak: ateş | tek atış | sahibi de vurulur |
| Frag | bas: at, tekrar bas: patlat | tek bomba | parçalar sahibini de vurur |
| Makineli | bas-tut: seri | 24 mermi | yavaşlama, sapma |
| Güdümlü | bas: at | tek füze | yavaş, sahibini de vurabilir |
| RC | bas: at, tekrar bas: patlat | tek füze | tank donar |
| Kalkan | otomatik | 4 sn | yok |
| Matkap | otomatik | 6 sn, 1 rakip | kısa menzil |

## 4. Testler

Her silah için `tests/sim/test_weapon_<ad>.gd`: kural testleri (adet, süre, sekme), determinizm, sahibi vurma, 5 mermi sınırına dahil olmama, kutu doğuşu kuralları (mesafe, en çok 2, ömür). Güdümlü füze: labirentte rakibe **her zaman** ulaşabildiğini 200 rastgele harita üzerinde doğrula (yol bulma yanlışsız).
