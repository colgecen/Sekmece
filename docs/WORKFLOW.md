# İş Akışı: Commit, Doğrulama, Push, Sürüm

Bu belge `CLAUDE.md` §2-3'ün ayrıntısıdır.

## 1. Dal stratejisi

- `main`: her zaman yeşil ve çalışır. Doğrudan push yok (geliştirici tek başına çalışıyorsa bile fazlar PR ile girer, CI kontrolü için).
- **Faz başına bir dal:** `phase/0-foundation`, `phase/1-maze`, … Faz içindeki her görev kendi commit(ler)i. Dal, fazın görevleri bitince `main`'e **PR** ile girer, **rebase merge** (squash yok, commit geçmişi Conventional kalır).
- Acil düzeltme: `fix/<kısa-ad>` dalı.
- Etiket: `vMAJOR.MINOR.PATCH` (SemVer), yalnız `main` üzerinde.

## 2. Her görev için döngü

```
git switch phase/<n>-<ad>              # yoksa: git switch -c phase/<n>-<ad> main
# 1) (mantık görevi) önce başarısız test yaz
# 2) kodu yaz
scripts/verify.sh quick                 # kırmızıysa düzelt
git add -p                              # yalnız bu değişiklik
git commit                              # Conventional mesaj; commit-msg hook doğrular
scripts/verify.sh full                  # kırmızıysa fix commit'i
git push -u origin HEAD                 # pre-push hook full'u tekrar çalıştırır
gh run watch                            # CI yeşil olmadan görev bitmedi
```

- `git add -p` ile yalnız ilgili parçaları ekle. Ayrı konular ayrı commit.
- Commit'ten sonra `verify full`, push'tan sonra CI: **iki ayrı doğrulama**, ikisi de yeşil.
- Yeşil değilken sonraki göreve **geçilmez**.

## 3. Conventional Commits

```
<type>(<scope>)[!]: <açıklama>

[gövde]

[alt bilgi]
```

### type

| type | Ne zaman | Sürüm etkisi |
|---|---|---|
| `feat` | kullanıcıya görünen yeni yetenek | MINOR |
| `fix` | hata düzeltme | PATCH |
| `perf` | performans iyileştirme | PATCH |
| `refactor` | davranış değişmeden yeniden düzenleme | - |
| `test` | yalnız test ekleme/düzenleme | - |
| `docs` | yalnız belge | - |
| `build` | proje/derleme/export ayarı, bağımlılık | - |
| `ci` | GitHub Actions, hook, betik | - |
| `chore` | bakım (gitignore, görev listesi güncellemesi) | - |
| `style` | biçimlendirme (anlam değişmez) | - |
| `revert` | geri alma | duruma göre |

### scope

`physics maze tank bullet weapons bots input ui i18n stats replay audio build config core game tasks deps release`

Birden çok scope virgülle: `feat(tank,input): ...`. Scope zorunlu değildir ama önerilir. Hook yalnız yukarıdaki scope'lara izin verir (listeye ekleme: `scripts/check-commit-msg.sh` + bu belge, `ci(tasks)` olarak ayrı commit).

### Kurallar

- Açıklama: **İngilizce, emir kipi, küçük harfle başlar**, sonda nokta yok, başlık satırı ≤ 72 karakter.
- Gövde: başlıktan sonra **boş satır**. "Ne" değil **neden** ve önemli ayrıntı. Satır ≤ 100 karakter.
- Alt bilgi: `Refs: T-021` (görev), `Closes #12` (issue), `BREAKING CHANGE: <açıklama>`.
- Kırıcı değişiklik: tür/scope sonrası `!` ve alt bilgide `BREAKING CHANGE:` (ayar dosyası biçimi, replay biçimi gibi).
- Merge/revert/fixup (`Merge `, `Revert "`, `fixup! `, `squash! `) mesajları hook'ta kabul edilir, `fixup!` push'tan önce `git rebase --autosquash` ile eritilir.
- Bir commit = tek mantıksal değişiklik. Biçimlendirme ile mantık aynı commit'te olmaz.

### Örnekler

```
feat(maze): generate maze with iterative backtracker

Uses an explicit stack instead of recursion so 40x22 grids cannot
overflow the GDScript call stack.

Refs: T-010
```

```
fix(physics): ignore re-collision when bullet moves away from wall

Bullets sitting exactly on a wall face after reflection hit the same
wall at t=0 and flipped twice. Skip hits where v·n >= 0.

Refs: T-021
```

```
test(physics): add 100k-bullet tunneling fuzz test
feat(input)!: store bindings per control mode
perf(physics): inline sweep_circle_aabb in the bullet hot loop
docs(tasks): mark T-021 done          # normalde aynı commit'te işaretlenir
ci: run verify full on phase branches
```

### Kötü örnekler

`update`, `fix stuff`, `WIP`, `feat: Added Tank.` (büyük harf, geçmiş zaman, nokta), `fix(ui): ...` ama yalnız dokümantasyon değişmiş.

## 4. Doğrulama komutları

| Komut | İçerik | Süre hedefi |
|---|---|---|
| `scripts/verify.sh quick` | veri doğrulama (JSON/CSV) + `gdformat --check` + `gdlint` + `tests/unit` | < 30 sn |
| `scripts/verify.sh full` | quick + Godot içe aktarma + `tests/unit` + `tests/sim` | < 5 dk |
| `scripts/verify.sh bench` | `tests/perf`, sonuç `tests/perf/results.json` | |
| `scripts/verify.sh docs` | yalnız veri doğrulama (belge/veri değişiklikleri için) | < 5 sn |
| `scripts/verify.sh auto` | değişen dosyalara göre `docs` ya da `full` seçer (hook'lar bunu kullanır) | |

Ortam değişkenleri: `GODOT` (godot yolu, varsayılan `godot`).

Doğrulama başarısızsa **commit/push yapılmaz**. Araç eksikse (Godot, gdtoolkit) hata mesajı eksik aracı söyler ve çıkış kodu 2 döner. "Atla" bayrağı yoktur.

## 5. Hook'lar (`scripts/install-hooks.sh` ile kurulur)

| Hook | Ne yapar |
|---|---|
| `commit-msg` | `scripts/check-commit-msg.sh` ile Conventional Commits biçimi |
| `pre-commit` | `scripts/verify.sh quick` (yalnız kod değiştiyse), aksi halde `docs` |
| `pre-push` | `scripts/verify.sh auto` |

`git config core.hooksPath scripts/hooks` ile etkinleşir. `--no-verify` kullanımı **yasaktır** ve CI aynı denetimleri yeniden yapar (atlatılamaz).

## 6. CI (`.github/workflows/ci.yml`)

Tetik: `main` ve `phase/**` dallarına push, tüm PR'lar. Adımlar: checkout (tam geçmiş), Python + gdtoolkit, Godot (sürüm `.godot-version`), **commit mesajı denetimi** (PR'daki her commit), `scripts/verify.sh full`. Perf sonucu artifact olarak yüklenir.

PR birleştirme koşulları: CI yeşil, PR şablonundaki kutular işaretli, `TASKS.md` kutuları güncel.

## 7. Pull request şablonu

`.github/pull_request_template.md`: Faz/görev numaraları, ne değişti, nasıl doğrulandı (test çıktısı), ekran görüntüsü (UI/tank), performans sayıları (fizik), belgeler güncel mi.

## 8. Sürüm ve changelog

- SemVer. İlk yayın adayı `v0.1.0` (Faz 3 sonu), `v1.0.0` Faz 10 sonu.
- `CHANGELOG.md` **Conventional Commits'ten üretilir** (`git-cliff`), elle düzenlenmez. Yapılandırma `cliff.toml` (T-104).
- Etiket atınca `release.yml` çalışır: Windows `.exe`, Linux `.x86_64` ve `.AppImage` derler, GitHub Release'e yükler, notları changelog'dan alır.
- Sürüm numarası `project.godot` içindeki `application/config/version` ve etiketle **aynı** olmalı (`scripts/check-version.sh`, T-104).

## 9. Geri alma

- Kırık commit: `git revert <sha>` (`revert(scope): ...`). Paylaşılan dalda `reset --hard` + force-push **yok**.
- Yanlış push edilen sır (token vb.): derhal geliştiriciye söyle, anahtarı yenile, geçmişten temizleme ayrı ve onaylı işlem.

## 10. Görev listesi disiplini

- `TASKS.md` kutusu **o görevin commit'inde** işaretlenir.
- Kapsam dışı fikir: sona `T-???` önerisi olarak eklenir (`docs(tasks): propose ...`), yapılmaz.
- Görev bölünmesi gerekirse (`T-021a`, `T-021b`) bölme commit'i ayrıdır.
