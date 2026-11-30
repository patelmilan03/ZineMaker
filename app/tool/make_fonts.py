"""Builds Courier Prime TTFs for Flutter from the @fontsource files the web
bundles (D14c), so both platforms draw identical glyphs.

Flutter reads TTF/OTF, not WOFF, and takes one file per weight, so the latin
and latin-ext subsets are merged. Every mapped character must keep the
1228/2048 em advance that textfit's courierMeasureEm assumes (D11e).

Run from app/:  python tool/make_fonts.py <path to web/node_modules>
Needs fontTools (pip install fonttools).
"""
import sys
from pathlib import Path

from fontTools.merge import Merger
from fontTools.ttLib import TTFont

node_modules = Path(sys.argv[1])
files = node_modules / "@fontsource" / "courier-prime" / "files"
out_dir = Path("assets/fonts")
out_dir.mkdir(parents=True, exist_ok=True)

for weight, name in [(400, "Regular"), (700, "Bold")]:
    tmp = []
    for subset in ["latin", "latin-ext"]:
        f = TTFont(files / f"courier-prime-{subset}-{weight}-normal.woff")
        f.flavor = None
        p = out_dir / f"_{subset}-{weight}.ttf"
        f.save(p)
        tmp.append(str(p))
    merged = Merger().merge(tmp)
    out = out_dir / f"CourierPrime-{name}.ttf"
    merged.save(out)
    for p in tmp:
        Path(p).unlink()

    font = TTFont(out)
    upm = font["head"].unitsPerEm
    hmtx = font["hmtx"]
    cmap = font.getBestCmap()
    bad = {chr(c): hmtx[g][0] for c, g in cmap.items() if hmtx[g][0] * 2048 != 1228 * upm}
    assert not bad, f"{out}: advances differ from 1228/2048 em: {list(bad.items())[:10]}"
    print(f"{out}: {len(cmap)} characters, all 1228/2048 em")
