"""Check localized text, full AZ/TR/RU alphabets and retained font coverage."""
import csv
import sys
from pathlib import Path
from fontTools.ttLib import TTFont

LETTERS = "abcdefghijklmnopqrstuvwxyzəğıöşüçİıƏĞÖŞÜÇ" + "ё" + "".join(map(chr,range(1072,1104)))
required = set(LETTERS + LETTERS.upper() + "0123456789")
with open("assets/mətn.csv",encoding="utf-8-sig") as stream:
    rows = list(csv.reader(stream))
    print(rows[0])
    localized = set("".join(value for row in rows[1:] for value in row[1:]))
used = localized | required
for root in ("scripts","scenes"):
    for path in Path(root).rglob("*.gd"):
        used.update(path.read_text())
used = {c for c in used if c.isprintable()}
if len(sys.argv) == 2:
    Path(sys.argv[1]).write_text("".join(sorted(used)))
else:
    original, subset = [TTFont(p) for p in sys.argv[1:]]
    before, after = [set(map(chr, f.getBestCmap())) for f in (original,subset)]
    print(len(before),len(after),"required",len(required),"used",len(used),"fallback","".join(sorted(used-before)))
    missing = (required | (used & before)) - after
    if missing:
        sys.exit("Missing " + "".join(sorted(missing)))
    for c in used & before:
        if original["hmtx"][original.getBestCmap()[ord(c)]] != subset["hmtx"][subset.getBestCmap()[ord(c)]]:
            sys.exit("Changed metrics " + c)
