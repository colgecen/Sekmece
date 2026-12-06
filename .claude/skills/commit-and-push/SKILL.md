---
name: commit-and-push
description: Her görev için commit, doğrulama ve push döngüsü. Conventional Commits, verify kapıları, CI izleme. Her commit ve push öncesi kullan.
---

# Commit ve Push Döngüsü

Bu skill `docs/WORKFLOW.md`'nin uygulanabilir özetidir. Atlanabilir adım yoktur.

## Döngü

1. **Durum:** `git status`, `git branch --show-current`. Yanlış daldaysan düzelt (`phase/<n>-<ad>`).
2. **Doğrula (quick):** `scripts/verify.sh quick`. Kırmızıysa **commit yok**, düzelt.
3. **Hazırla:** `git add -p` ile yalnız bu görevin değişikliklerini ekle. `TASKS.md` kutusunu aynı commit'e dahil et.
4. **Mesaj yaz:**
   - `type(scope): emir kipi küçük harf özet` (≤ 72, İngilizce, nokta yok)
   - type: `feat fix perf refactor test docs build ci chore style revert`
   - scope: `physics maze tank bullet weapons bots input ui i18n stats replay audio build config core game tasks deps release`
   - Neden önemliyse gövde (boş satırdan sonra), alt bilgi `Refs: T-xxx`
5. **Commit:** `git commit`. `commit-msg` hook'u reddederse mesajı düzelt. `--no-verify` **asla**.
6. **Doğrula (full):** `scripts/verify.sh full`. Kırmızıysa `fix(scope): ...` commit'i at, tekrarla.
7. **Push:** `git push -u origin HEAD`. (pre-push hook doğrulamayı yineler.)
8. **CI:** `gh run watch`. Kırmızıysa log'u oku, kök nedeni düzelt, yeni commit. Kırmızı CI ile görev bitmez.
9. **Rapor:** 3-5 satır: ne yapıldı, hangi test(ler) geçti (sayılarla), sıradaki görev.

## Hızlı kontrol listesi (commit'ten önce)

- [ ] Tek mantıksal değişiklik
- [ ] Test eklendi/güncellendi (mantık/fizik ise önce kırmızı görüldü)
- [ ] Sihirli sayı yok, `balance.json` kullanıldı
- [ ] Kullanıcıya görünen metin `tr()` anahtarı
- [ ] `TASKS.md` kutusu işaretli
- [ ] Belge güncel (davranış değiştiyse ilgili `docs/*.md`)

## Mesaj örnekleri

```
feat(physics): add swept bullet reflection at wall corners
fix(input): keep heading when no direction key is pressed
test(maze): add connectivity fuzz test for 500 seeds
perf(physics): inline sweep_circle_aabb in the bullet loop
docs(controls): document mouse mode turret behavior
feat(config)!: rename bullet.ttl to bullet.lifetime
```

## Hata durumları

| Durum | Ne yap |
|---|---|
| Godot/gdtoolkit yok | Eksik aracı söyle, kurulum komutunu ver, "doğrulanmadı" raporla, **commit etme** |
| Test kararsız (bazen geçer) | Hata kabul et, tohumu/koşulu sabitle, kök nedeni bul. Yeniden çalıştırıp geçince geçme |
| Yanlış mesajla commit'lendi (push edilmedi) | `git commit --amend` ile düzelt |
| Yanlış mesaj push edildi | Paylaşılan dalda yeniden yazma. Geliştiriciye sor |
| Çakışma (rebase) | Kaynağı anla, testleri yeniden çalıştır, çözüm commit'i |
| Sır/token eklendi | Dur, geliştiriciye hemen bildir |
