"""Builds Anek Latin for Flutter, the cutting mat's one typeface (OFL-1.1),
from the same @fontsource file as the web app.

Text and headings use the normal width. The logo's narrow and wide letters are
two more cuts of the width axis.

Run from app/ after `npm ci` in web/:  python tool/make_mat_fonts.py
Needs fontTools and brotli (pip install fonttools brotli).
"""
import shutil
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

PKG = Path("../web/node_modules/@fontsource-variable/anek-latin")
SRC = PKG / "files/anek-latin-latin-standard-normal.woff2"
OUT = Path("assets/fonts")

CUTS = [("AnekLatin", w, 100, n) for w, n in [(400, "Regular"), (500, "Medium"), (600, "SemiBold"), (700, "Bold"), (800, "ExtraBold")]]
CUTS += [("AnekLatinNarrow", 800, 80, "ExtraBold"), ("AnekLatinWide", 800, 125, "ExtraBold")]

for family, weight, width, name in CUTS:
    font = instantiateVariableFont(TTFont(SRC), {"wght": weight, "wdth": width}, updateFontNames=False)
    font.flavor = None
    path = OUT / f"{family}-{name}.ttf"
    font.save(path)
    print(path, path.stat().st_size)
shutil.copy(PKG / "LICENSE", OUT / "OFL-AnekLatin.txt")
