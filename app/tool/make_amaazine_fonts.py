"""Builds the AmaaZine UI fonts for Flutter: Rubik (headlines) and Plus Jakarta
Sans (text), both OFL-1.1, the same families as the web app.

Source: the latin variable WOFF2 files of @fontsource-variable/rubik and
@fontsource-variable/plus-jakarta-sans (web/node_modules after `npm ci`).
Flutter takes one file per weight, so static instances are cut.

Run from app/:  python tool/make_amaazine_fonts.py [path-to-node_modules/@fontsource-variable]
Needs fontTools and brotli (pip install fonttools brotli).
"""
import sys
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("../web/node_modules/@fontsource-variable")
out_dir = Path("assets/fonts")
out_dir.mkdir(parents=True, exist_ok=True)

JOBS = [
    ("rubik/files/rubik-latin-wght-normal.woff2", "Rubik", [(600, "SemiBold"), (700, "Bold"), (800, "ExtraBold")]),
    ("plus-jakarta-sans/files/plus-jakarta-sans-latin-wght-normal.woff2", "PlusJakartaSans",
     [(400, "Regular"), (500, "Medium"), (600, "SemiBold"), (700, "Bold"), (800, "ExtraBold")]),
]

for src, family, weights in JOBS:
    for weight, name in weights:
        f = TTFont(root / src)
        inst = instantiateVariableFont(f, {"wght": weight}, updateFontNames=False)
        inst.flavor = None
        p = out_dir / f"{family}-{name}.ttf"
        inst.save(p)
        print(p, p.stat().st_size)
