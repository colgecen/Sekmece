# Üçüncü taraf bileşenler

## Dağıtılan dosyalarda bulunanlar

### Godot Engine 4.7.2 (MIT)

Derlenmiş oyun motoru içerir. <https://godotengine.org/license>

```
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and
associated documentation files (the "Software"), to deal in the Software without restriction,
including without limitation the rights to use, copy, modify, merge, publish, distribute,
sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or
substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT
NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

Motorun kendi içinde kullandığı kitaplıkların (FreeType, mbedTLS, zstd ve diğerleri) lisansları:
<https://docs.godotengine.org/en/stable/about/complying_with_licenses.html>

### Barlow Semi Condensed yazı tipi (SIL OFL 1.1)

Copyright 2017 The Barlow Project Authors (<https://github.com/jpt/barlow>).
Lisans metni: `assets/fonts/OFL.txt`.

## Yalnız geliştirmede kullanılanlar (dağıtılmaz)

| Bileşen | Lisans | Kullanım |
|---|---|---|
| GUT (Godot Unit Test), `addons/gut` | MIT, Copyright (c) 2018 Tom "Butch" Wesley | testler; dışa aktarmaya girmez |
| gdtoolkit | MIT | biçim ve lint |
| git-cliff | MIT / Apache-2.0 | sürüm notları |
| appimagetool | MIT | AppImage paketleme (çalışma zamanı AppImage'a gömülür) |

## Oyuna özgü varlıklar

Sesler `tools/gen_sfx.py`, simge `tools/gen_icon.gd` ile üretilir; tank ve harita çizimleri kodla
yapılır. Başka bir oyundan görsel, ses ya da kod alınmamıştır.
