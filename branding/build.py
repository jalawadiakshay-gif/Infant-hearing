"""
Builds every Baalshravya logo asset from one design.

    python branding/build.py

Needs: Python (Pillow, fontTools) and the admin dashboard's node_modules
(sharp renders the SVGs). Fonts: the Noto Sans files bundled with the app.

Outputs
  branding/                 master SVGs + PNG exports
  infant_hearing_app/       app logo, Android (legacy + adaptive), iOS
  admin_dashboard/app/      favicon.ico + icon.svg
"""
import json
import os
import subprocess
import tempfile

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAND = os.path.join(ROOT, "branding")
APP = os.path.join(ROOT, "infant_hearing_app")
DASH = os.path.join(ROOT, "admin_dashboard")
FONTS = os.path.join(APP, "google_fonts")

BLUE = "#0B63B6"   # clinical blue (actions, brand)
TEAL = "#0E7C86"   # care teal (hearing / sound)
MINT = "#BFE9EC"   # sound waves on the tile
INK = "#0F1E2E"
SLATE = "#475569"

# ── The mark (512 × 512 design grid) ────────────────────────────────────────
# An ear, facing the incoming sound, with a curled newborn as its inner part:
# early hearing screening for infants.
EAR = ("M192 224 C 192 152, 246 106, 302 106 C 364 106, 412 154, 412 222 "
       "C 412 284, 366 306, 358 352 C 352 390, 324 414, 290 414 C 258 414, 236 394, 232 370 "
       "C 229 350, 242 338, 240 318 C 238 296, 218 286, 210 272 C 200 258, 192 244, 192 224 Z")
BABY_HEAD = (300, 204, 31)
BABY_BODY = ("M308 244 C 338 246, 350 276, 342 302 C 334 328, 304 340, 280 330 "
             "C 264 323, 260 306, 270 296 C 280 286, 298 292, 308 286 C 320 278, 312 260, 308 244 Z")
WAVE_IN = "M152 200 A 90 90 0 0 0 152 316"
WAVE_OUT = "M106 166 A 150 150 0 0 0 106 350"


def mark_group(ear_fill, wave_in, wave_out, uid, wave_out_opacity="0.8"):
    """Ear with the baby cut out (transparent) + two sound waves."""
    cx, cy, r = BABY_HEAD
    return f"""<defs>
    <mask id="{uid}-baby" maskUnits="userSpaceOnUse" x="0" y="0" width="512" height="512">
      <rect width="512" height="512" fill="#fff"/>
      <circle cx="{cx}" cy="{cy}" r="{r}" fill="#000"/>
      <path fill="#000" d="{BABY_BODY}"/>
    </mask>
  </defs>
  <path mask="url(#{uid}-baby)" fill="{ear_fill}" d="{EAR}"/>
  <path d="{WAVE_IN}" fill="none" stroke="{wave_in}" stroke-width="24" stroke-linecap="round"/>
  <path d="{WAVE_OUT}" fill="none" stroke="{wave_out}" stroke-width="24" stroke-linecap="round" opacity="{wave_out_opacity}"/>"""


def gradient(uid):
    return f"""<linearGradient id="{uid}-bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="{BLUE}"/>
      <stop offset="1" stop-color="{TEAL}"/>
    </linearGradient>"""


def tile_svg(rounded=True, uid="bs"):
    rx = ' rx="116"' if rounded else ""
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
  <title>Baalshravya</title>
  <defs>
    {gradient(uid)}
  </defs>
  <rect width="512" height="512"{rx} fill="url(#{uid}-bg)"/>
  {mark_group("#fff", MINT, MINT, uid)}
</svg>
"""


def symbol_svg(ear=BLUE, waves=TEAL, uid="bs"):
    """The mark without the tile, cropped to its content."""
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="70 94 356 332">
  <title>Baalshravya</title>
  {mark_group(ear, waves, waves, uid, wave_out_opacity="0.7")}
</svg>
"""


def foreground_svg(scale):
    """Adaptive-icon foreground: white mark centred on a transparent canvas."""
    # Mark content spans x 82..424, y 106..414 → centre (253, 260).
    tx = 256 - 253 * scale
    ty = 256 - 260 * scale
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
  <g transform="translate({tx:.2f} {ty:.2f}) scale({scale})">
  {mark_group("#fff", MINT, MINT, "fg")}
  </g>
</svg>
"""


def notification_svg():
    """Android status-bar icon: the mark in white on transparent, ~2 dp padding."""
    # Mark content spans x 82..424, y 106..414 (centre 253, 260); 416 square around it.
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="45 52 416 416">
  {mark_group("#fff", "#fff", "#fff", "nt", wave_out_opacity="1")}
</svg>
"""


# ── Wordmark (text converted to outlines, so it renders the same everywhere) ─
class Font:
    def __init__(self, file):
        self.tt = TTFont(os.path.join(FONTS, file))
        self.glyphs = self.tt.getGlyphSet()
        self.cmap = self.tt.getBestCmap()
        self.upm = self.tt["head"].unitsPerEm

    def path(self, text, x, y, size, tracking=0.0):
        """SVG path data for `text` with its baseline at y; returns (d, end_x)."""
        s = size / self.upm
        pen = SVGPathPen(self.glyphs)
        for ch in text:
            name = self.cmap[ord(ch)]
            self.glyphs[name].draw(TransformPen(pen, (s, 0, 0, -s, x, y)))
            x += self.glyphs[name].width * s + tracking
        return pen.getCommands(), x - tracking


def horizontal_svg(dark=False):
    bold, regular = Font("NotoSans-Bold.ttf"), Font("NotoSans-Regular.ttf")
    baal, x = bold.path("Baal", 312, 168, 112)
    shravya, x2 = bold.path("shravya", x, 168, 112)
    tag, x3 = regular.path("EARLY INFANT HEARING SCREENING", 316, 236, 33, tracking=3.2)
    width = int(max(x2, x3) + 36)
    c_baal, c_shravya, c_tag = ("#FFFFFF", "#FFFFFF", "#D9E8F7") if dark else (TEAL, BLUE, SLATE)
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} 320">
  <title>Baalshravya — Early infant hearing screening</title>
  <g transform="translate(32 32) scale(0.5)">
    <defs>{gradient("lk")}</defs>
    <rect width="512" height="512" rx="116" fill="url(#lk-bg)"/>
    {mark_group("#fff", MINT, MINT, "lk")}
  </g>
  <path fill="{c_baal}" d="{baal}"/>
  <path fill="{c_shravya}" d="{shravya}"/>
  <path fill="{c_tag}" d="{tag}"/>
</svg>
"""


# ── Rendering ────────────────────────────────────────────────────────────────
RENDER = os.path.join(BRAND, "render.mjs")


def render(svg_text, out_png, width, height=None):
    with tempfile.NamedTemporaryFile("w", suffix=".svg", delete=False, encoding="utf-8") as f:
        f.write(svg_text)
        src = f.name
    try:
        subprocess.run(["node", RENDER, src, out_png, str(width), str(height or width)], check=True,
                       capture_output=True)
    finally:
        os.unlink(src)


def flatten(png, color=BLUE):
    """iOS icons must not have transparency."""
    im = Image.open(png).convert("RGBA")
    bg = Image.new("RGBA", im.size, color)
    bg.alpha_composite(im)
    bg.convert("RGB").save(png)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def main():
    # Master files
    write(os.path.join(BRAND, "logo-mark.svg"), tile_svg())
    write(os.path.join(BRAND, "logo-symbol.svg"), symbol_svg())
    write(os.path.join(BRAND, "logo-symbol-white.svg"), symbol_svg("#FFFFFF", "#FFFFFF"))
    write(os.path.join(BRAND, "logo-horizontal.svg"), horizontal_svg())
    write(os.path.join(BRAND, "logo-horizontal-white.svg"), horizontal_svg(dark=True))
    render(tile_svg(), os.path.join(BRAND, "logo-mark-1024.png"), 1024)
    lockup = horizontal_svg()
    w = int(lockup.split('viewBox="0 0 ')[1].split(" ")[0])
    render(lockup, os.path.join(BRAND, "logo-horizontal.png"), w * 2, 640)

    # Flutter app: in-app logo (rounded tile, transparent corners)
    render(tile_svg(), os.path.join(APP, "assets", "images", "app_logo.png"), 1024)

    # Android legacy launcher icons (rounded tile)
    res = os.path.join(APP, "android", "app", "src", "main", "res")
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        render(tile_svg(), os.path.join(res, f"mipmap-{folder}", "ic_launcher.png"), px)
    # Android 8+ adaptive icon: gradient background + white mark in the safe zone
    for folder, px in {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}.items():
        render(foreground_svg(0.70), os.path.join(res, f"mipmap-{folder}", "ic_launcher_foreground.png"), px)
    write(os.path.join(res, "drawable", "ic_launcher_background.xml"), f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Baalshravya launcher background (generated by branding/build.py) -->
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="315" android:startColor="{BLUE}" android:endColor="{TEAL}" />
</shape>
""")
    write(os.path.join(res, "mipmap-anydpi-v26", "ic_launcher.xml"), """<?xml version="1.0" encoding="utf-8"?>
<!-- Generated by branding/build.py -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""")

    # Notification (status-bar) icon: white silhouette, 24 dp
    for folder, px in {"mdpi": 24, "hdpi": 36, "xhdpi": 48, "xxhdpi": 72, "xxxhdpi": 96}.items():
        render(notification_svg(), os.path.join(res, f"drawable-{folder}", "ic_stat_notify.png"), px)
    write(os.path.join(res, "raw", "keep.xml"), """<?xml version="1.0" encoding="utf-8"?>
<!-- The notification icon is only referenced from Dart code: keep it when
     release builds shrink unused resources. (Generated by branding/build.py) -->
<resources xmlns:tools="http://schemas.android.com/tools"
    tools:keep="@drawable/ic_stat_notify" />
""")

    # iOS: full-bleed square, no transparency (iOS rounds the corners itself)
    icon_set = os.path.join(APP, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    with open(os.path.join(icon_set, "Contents.json"), encoding="utf-8") as f:
        images = json.load(f)["images"]
    for img in images:
        name = img.get("filename")
        if not name:
            continue
        pt = float(img["size"].split("x")[0])
        px = round(pt * int(img["scale"].rstrip("x")))
        out = os.path.join(icon_set, name)
        render(tile_svg(rounded=False), out, px)
        flatten(out)

    # Admin dashboard: favicon + app icon (Next.js file conventions), PDF-report logo
    write(os.path.join(DASH, "app", "icon.svg"), tile_svg())
    os.makedirs(os.path.join(DASH, "public"), exist_ok=True)
    render(tile_svg(), os.path.join(DASH, "public", "logo-mark-128.png"), 128)
    tmp = os.path.join(BRAND, "_favicon.png")
    render(tile_svg(), tmp, 256)
    Image.open(tmp).save(os.path.join(DASH, "app", "favicon.ico"), sizes=[(16, 16), (32, 32), (48, 48), (256, 256)])
    os.unlink(tmp)
    print("Logo assets written.")


if __name__ == "__main__":
    main()
