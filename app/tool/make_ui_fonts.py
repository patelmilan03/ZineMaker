"""Builds the UI font (Nunito, OFL-1.1) for Flutter from the demo's inlined
variable font, so the app's UI type matches the demo (M6).

The demo ships Nunito as one variable WOFF2 (weights 200-1000) inside
zinemaker-handoff/app/css/fonts.css. Flutter takes one file per weight, so
static instances are cut at the weights the demo's CSS uses.

Run from app/:  python tool/make_ui_fonts.py
Needs fontTools and brotli (pip install fonttools brotli).
"""
import base64
import io
import re
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

css = Path("../zinemaker-handoff/app/css/fonts.css").read_text(encoding="utf-8")
m = re.search(r"font-family: 'Nunito'; src: url\(data:font/woff2;base64,([^)]+)\)", css)
assert m, "Nunito not found in fonts.css"
raw = base64.b64decode(m.group(1))
out_dir = Path("assets/fonts")
out_dir.mkdir(parents=True, exist_ok=True)

for weight, name in [(400, "Regular"), (600, "SemiBold"), (700, "Bold"), (800, "ExtraBold")]:
    f = TTFont(io.BytesIO(raw))
    inst = instantiateVariableFont(f, {"wght": weight}, updateFontNames=False)
    inst.flavor = None
    p = out_dir / f"Nunito-{name}.ttf"
    inst.save(p)
    print(p, p.stat().st_size)
