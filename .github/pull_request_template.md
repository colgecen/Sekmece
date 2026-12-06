## Faz / görevler

<!-- Örn. Faz 2 · T-020, T-021 -->

## Ne değişti

<!-- 3-6 madde, neden odaklı -->

## Nasıl doğrulandı

```
scripts/verify.sh full   →  (çıktının özeti: test sayısı, geçen/kalan)
```

- [ ] `verify.sh full` yeşil
- [ ] CI yeşil
- [ ] Yeni/değişen davranış için test var (mantık/fizik: önce kırmızı görüldü)

## Kanıt

- [ ] UI/tank değişikliği: 1280x720 ve 1920x1080 ekran görüntüsü, TR ve EN
- [ ] Fizik/bot değişikliği: `verify.sh bench` sonuçları (P-TICK-1 vb.) ve bütçe karşılaştırması
- [ ] Determinizm testleri (S-DET-*) yeşil

## Kontrol listesi

- [ ] Commit mesajları Conventional Commits, tek mantıksal değişiklik/commit
- [ ] `TASKS.md` kutuları işaretli
- [ ] İlgili `docs/*.md` güncel
- [ ] Sihirli sayı yok (`data/balance.json`), gömülü metin yok (`tr()`)
- [ ] `docs/UI.md` yasakları ihlal edilmedi
- [ ] Orijinal oyundan görsel/ses/kod kopyalanmadı
