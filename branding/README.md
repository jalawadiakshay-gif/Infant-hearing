# Baalshravya logo

An ear turned toward the sound, with a curled newborn cut out of it, plus two
sound waves. *Baal* = child, *shravya* = hearing.

| File | Use |
|---|---|
| `logo-mark.svg` / `logo-mark-1024.png` | App icon tile (rounded square) |
| `logo-symbol.svg` | Mark without the tile, for white backgrounds (letterheads, PDFs) |
| `logo-symbol-white.svg` | White mark for brand-coloured or dark backgrounds |
| `logo-horizontal.svg` / `.png` | Mark + name + "Early infant hearing screening" |
| `logo-horizontal-white.svg` | Same, for dark backgrounds |

Colours: clinical blue `#0B63B6`, care teal `#0E7C86`, sound mint `#BFE9EC`, ink `#0F1E2E`.
Wordmark: Noto Sans Bold (outlined, no font needed).

## Rebuild every icon after changing the design

```bash
python branding/build.py
```

Writes the app logo (`infant_hearing_app/assets/images/app_logo.png`), Android launcher icons
(legacy + adaptive + monochrome), the white notification icon (`drawable*/ic_stat_notify.png` + `raw/keep.xml`), the iOS icon set, and the dashboard favicon
(`admin_dashboard/app/favicon.ico`, `app/icon.svg`). The dashboard's inline logo
(`admin_dashboard/components/logo.tsx`) uses the same geometry; update it too if the shape changes.
Requires Python with Pillow + fontTools and `npm install` in `admin_dashboard` (for sharp).
