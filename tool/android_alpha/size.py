"""Validate AOT and ABI, then report actual compressed sizes in Actions."""
from collections import Counter
from pathlib import Path
from sys import argv
from zipfile import ZipFile


def group(name):
    if name.startswith("lib/"):
        return "/".join(name.split("/")[:2])
    if name.endswith(".dex"):
        return "dex"
    if name.startswith("assets/"):
        if name.endswith((".ttf", ".otf", ".ttc")):
            return "assets/fonts"
        if "foliate-js/" in name:
            return "assets/Foliate (including PDF.js)"
        if name.endswith((".png", ".jpg", ".jpeg", ".webp", ".svg")):
            return "assets/images"
        return "assets/other"
    return "res" if name.startswith("res/") or name == "resources.arsc" else "other"


apk = Path(argv[1])
with ZipFile(apk) as archive:
    names = set(archive.namelist())
    abis = {n.split("/")[1] for n in names if n.startswith("lib/")}
    if abis != {"arm64-v8a"}:
        raise SystemExit(f"Unexpected ABI set {abis}")
    for lib in ("libflutter.so", "libapp.so"):
        if f"lib/arm64-v8a/{lib}" not in names:
            raise SystemExit(f"Missing {lib}")
    if "assets/flutter_assets/kernel_blob.bin" in names or archive.testzip():
        raise SystemExit("Unexpected debug kernel or corrupt APK")
    entries = sorted(archive.infolist(), key=lambda e: e.compress_size, reverse=True)

totals = Counter()
for entry in entries:
    totals[group(entry.filename)] += entry.compress_size
size = apk.stat().st_size
totals["ZIP and signing overhead"] = size - sum(totals.values())
baseline = 28_690_183  # Anx Reader 1.15.0-beta.13 ARM64 release
print(f"### APK {size:,} bytes ({size - baseline:+,} vs Anx ARM64 {baseline:,})")
print("| Group | Bytes |\n|---|---:|")
for key, count in totals.most_common():
    print(f"| {key} | {count:,} |")
print("\n| Largest entries | Compressed bytes |\n|---|---:|")
for entry in entries[:12]:
    print(f"| `{entry.filename}` | {entry.compress_size:,} |")
print()
