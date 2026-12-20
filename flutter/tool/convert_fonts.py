# Flutter reads TrueType/OpenType files, not the web's WOFF/WOFF2. This unpacks the app's bundled fonts into
# flutter/assets/fonts unchanged: WOFF and WOFF2 are only compressed wrappers around the same font tables.
import sys, pathlib
from fontTools.ttLib import TTFont
src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for f in sorted(list(src.glob("quran/*.woff")) + list(src.glob("indopak/*.woff2"))):
    t = TTFont(str(f)); t.flavor = None
    dest = out / (f.stem + (".otf" if "CFF " in t else ".ttf"))
    t.save(str(dest)); print(f.name, "->", dest.name)
