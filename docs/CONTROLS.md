# Kontroller

Her yerel oyuncunun **kendi** kontrol modu, tuş atamaları ve dönüş stili vardır. Çekirdek yalnızca `InputFrame` görür (bkz. PHYSICS §10).

## 1. InputFrame

```
InputFrame {
  move_x: int      # -1, 0, 1  (yön/fare modu: doğu +1, batı -1)
  move_y: int      # -1, 0, 1  (yön/fare modu: güney +1, kuzey -1; ekran koordinatı)
  turn:   int      # -1, 0, 1  (yalnız klasik mod: sol -1, sağ +1)
  thrust: int      # -1, 0, 1  (yalnız klasik mod: geri -1, ileri +1)
  fire:   bool     # basılı
  fire_pressed: bool   # kenar (bu tick'te yeni basıldı)
  aim_angle: float # yalnız fare modu, radyan, NaN = yok
  cancel: bool     # girdi duraklama / odak kaybı / kol çıkmasıyla bırakıldı (oyuncu bırakmadı)
}
```

Tüm modlar bu yapıya çevrilir. Çeviri `src/game/input_router.gd` içinde, çekirdek dışında.

## 2. Modlar

### 2.1 Klasik (orijinal his)

| Eylem | Etki |
|---|---|
| Sol / Sağ | olduğu yerde döner (300°/sn) |
| İleri | baktığı yöne 1.8 hücre/sn |
| Geri | **yüzü dönmeden** geriye 1.0 hücre/sn |
| Ateş | mermi |

Dönüş ve hareket aynı anda olur. İleri+geri birlikte = durur.

### 2.2 Yön (mutlak yön)

Dört tuş **harita yönleridir**: Kuzey (yukarı), Güney (aşağı), Doğu (sağ), Batı (sol).

- Tuşa basınca tank **o yöne döner ve o yöne gider**. "Geri" diye bir şey yok: Güney tuşu ekranda aşağı demektir.
- İki bitişik yön birlikte basılırsa çapraz (8 yön). Karşıt yönler (K+G, D+B) birbirini iptal eder.
- Hiç tuş basılı değilse durur, **yönü korur**.
- Hız her yönde ileri hız (1.8 hücre/sn).

**Dönüş stili** (ayar, oyuncu başına):

| Stil | Davranış |
|---|---|
| **Anında** (varsayılan öneri) | Tuşa basılan tick'te yön hedefe atlar. Süre kaybı yok. Hareket aynı tick'te başlar |
| Akıcı | Hedef yöne en kısa yoldan 300°/sn ile döner. Hız çarpanı = `clamp(cos(açı_farkı), 0, 1)` (hizalanana kadar yavaş) |

Anında modda yön değişince gövde OBB'si bir tick içinde döner. Duvar çözümü (PHYSICS §5) itmeyi halleder, ince koridorda köşe çok küçük itilir ama içeri geçmez. Bu mod için "dar koridorda 8 yönde ardışık dönüş" testi zorunlu (TESTING).

### 2.3 Fare

- **Namlu fareyi izler** (kule gövdeden bağımsız döner). Sol tık = ateş.
- Gövdenin yönü hareket yönüdür (Yön modundaki gibi), **kule** ise `aim_angle`'a anında bakar. Doğuş noktası kule yönüne göredir.
- Hareket alt seçeneği (ayar):
  - **WASD + fare** (varsayılan): dört tuş mutlak yön, Yön modu gibi.
  - **Sağ tıkla git:** sağ tık hedef hücreyi seçer, tank BFS yoluyla oraya gider, yeni tık yolu değiştirir.
- Fare modunda ekranda küçük nişan imleci. Sistem imleci gizlenir (maç sırasında).
- Tek fare olduğundan **aynı anda yalnızca bir oyuncu** fare modunda olabilir (ayar ekranı engeller).

Klasik ve Yön modlarında kule, gövdeyle aynı yöne bakar (`turret_angle = hull_angle`).

## 3. Varsayılan tuşlar

**1. oyuncu varsayılan olarak Fare modundadır** (WASD hareket, sol tık ateş); 2-4. oyuncular Klasik moddadır. Kolu kendiliğinden atanan fare oyuncusu fareyi de kullanmayı sürdürür; nişanı en son oynatılan alır.

Tüm atamalar değiştirilebilir. İlk açılış varsayılanları:

| Oyuncu | Mod | Tuşlar | Ateş |
|---|---|---|---|
| 1 | Klasik | W ileri, S geri, A sol, D sağ | Q |
| 2 | Klasik | ↑ ileri, ↓ geri, ← sol, → sağ | Sağ Shift |
| 3 | Klasik | I ileri, K geri, J sol, L sağ | O |
| 4 | Klasik | Numpad 8 / 5 / 4 / 6 | Numpad 0 |

Yön modunu seçince aynı fiziksel tuşlar Kuzey/Güney/Doğu/Batı olarak yeniden yorumlanır (W=K, S=G, D=Do, A=B). Mod başına ayrı atama saklanır, mod değişince kullanıcının önceki atamaları geri gelir.

Gamepad (Xbox/PlayStation düzeni, tak-çalıştır):

| Mod | Hareket | Ateş |
|---|---|---|
| Klasik | Sol çubuk X dön, Y ileri/geri (ölü bölge 0.25) | A / ✕ ya da RT / R2 |
| Yön | Sol çubuk yönü = hedef yön (ölü bölge 0.25), ya da D-pad | aynı |
| Fare | Sağ çubuk nişan, sol çubuk hareket | aynı |

Gamepad takılınca bildirim gösterilir. Oyuncu başına `gamepad` ayarı: `auto` (varsayılan), `none` ya da aygıt numarası. `auto` kollar **sondaki oyuncudan** başlayarak dağıtılır (2 oyuncu 1 kol: kol 2. oyuncunun, 1. oyuncu klavyede); kol sayısı yeterse oyuncu sırasıyla. Takılı kolun sahibi oyun sırasında değişmez. Kullanılan kol çıkarılınca oyun duraklar; aynı kol geri takılınca ya da Enter ile devam eder. Klavye ataması kolla birlikte de çalışır. Fare modunda kolu olan oyuncu fareyi kullanmaz (sağ çubukla nişan alır).

Sabit (değiştirilemez): `Esc` duraklat/geri, `F11` tam ekran, `F3` hata ayıklama kaplaması.

## 4. Tuş atama arayüzü

- Ayarlar > Kontroller: oyuncu sekmeleri (1-4). Her sekmede: **Mod** (Klasik/Yön/Fare), **Dönüş stili** (yalnız Yön), eylem listesi.
- Her eylem **2 bağlama** tutar (birincil + ikincil). Satıra tıkla → "Bir tuşa bas…" → atandı. `Esc` iptal, `Delete` temizle.
- Klavye, fare düğmeleri ve gamepad düğmeleri aynı akışla atanır.
- **Çakışma:** aynı kapsamda (aynı oyuncu + aynı mod, ya da farklı oyuncular arasında aynı cihaz) bir tuş iki eyleme atanırsa uyarı ("Bu tuş başka bir eyleme atanmış: …") ve **Değiş tokuş** / **İptal** seçenekleri. Sessizce üstüne yazmak yok.
- "Varsayılana dön" düğmesi (sekme başına, onaylı).
- Kayıt: `user://settings.json` içinde `controls` bölümü, `version` alanlı.

```json
{
  "version": 1,
  "controls": {
    "players": [
      {
        "mode": "direction",
        "turn_style": "instant",
        "mouse_move": "keys",
        "bindings": {
          "classic":   {"forward": ["key:W", null], "back": ["key:S", null],
                         "left": ["key:A", null], "right": ["key:D", null], "fire": ["key:Q", null]},
          "direction": {"north": ["key:W", null], "south": ["key:S", null],
                         "east": ["key:D", null], "west": ["key:A", null], "fire": ["key:Q", null]},
          "mouse":     {"north": ["key:W", null], "south": ["key:S", null],
                         "east": ["key:D", null], "west": ["key:A", null], "fire": ["mouse:1", null]}
        }
      }
    ]
  }
}
```

Bağlama biçimi: `key:<Godot keycode adı>` (sağ/sol ayrımı gereken tuşta `:right` / `:left` eki, ör. `key:Shift:right`), `mouse:<düğme>`, `pad:<aygıt>:<düğme|eksen±>`. Fiziksel tuş konumu (`physical_keycode`) kullanılır, böylece Türkçe Q klavyede de WASD konumu bozulmaz.

## 5. Silah kullanımı

Silah ayrı tuş istemez: **Ateş tuşu** elindeki silahı kullanır (yoksa normal mermi).
- Lazer: ateş tuşu basılı tutulurken nişan çizgisi görünür, bırakınca ateşler. Duraklama gibi bir sebeple tuş bırakılmış sayılırsa (`cancel`) nişan ateşlemeden iptal olur.
- Uzaktan füze: ateş sonrası tank donar, **hareket tuşları** füzeyi yönlendirir (aynı `turn` / `move_x`, `move_y` alanları; "sağ tıkla git" açıkken de tuşlar geçerli), tekrar ateş füzeyi patlatır.
- Makineli tüfek: ateş tuşu basılı tutulurken seri atış.

## 6. Testler

`TESTING.md` §Girdi: yön modunda 8 yön eşlemesi, karşıt tuş iptali, anında dönüşte aynı-tick hareket, klasikte geri tuşunun yüzü döndürmemesi, bağlama çakışma algılama, ayar dosyası gidiş-dönüş, bozuk dosya kurtarma.
