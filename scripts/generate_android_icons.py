#!/usr/bin/env python3
"""Generate Android launcher resources from the G19 SVG layers; no Flutter build."""
from pathlib import Path
import argparse
import subprocess
from tempfile import TemporaryDirectory
from PIL import Image, ImageDraw, ImageChops

DENSITIES = {"mdpi":1, "hdpi":1.5, "xhdpi":2, "xxhdpi":3, "xxxhdpi":4}
RESAMPLE = Image.Resampling.LANCZOS
NORMAL_SCALE = 1.05  # Square/normal resource only; round resource is unchanged.

def render(source, dest):
    subprocess.run(["inkscape", str(source), "--export-type=png",
                    "--export-filename=" + str(dest), "--export-width=1080",
                    "--export-height=1080"], check=True)
    with Image.open(dest) as im:
        return im.convert("RGBA")

def save_webp(image, path):
    image.save(path, format="WEBP", lossless=True, method=6, exact=True)

def circle(image):
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).ellipse((0, 0, image.width - 1, image.height - 1), fill=255)
    out = image.copy()
    out.putalpha(ImageChops.multiply(out.getchannel("A"), mask))
    return out

def generate(root):
    brand = root / "docs" / "brand"
    android = root / "android" / "app" / "src" / "main"
    original = Image.open(brand / "G19-Original-Contour.png").convert("RGBA")
    with TemporaryDirectory() as temp:
        layers = {name: render(brand / f"G19-Android-{name}.svg",
                               Path(temp) / f"{name}.png")
                  for name in ("Background", "Foreground", "Monochrome")}
        # Render vector source again at the slightly larger normal scale.
        # The round variant uses the original conservative geometry.
        extent = 108 / NORMAL_SCALE
        inset = (108 - extent) / 2
        enlarged = {}
        for name in ("Foreground", "Monochrome"):
            source = brand / f"G19-Android-{name}.svg"
            xml = source.read_text(encoding="utf-8")
            assert 'viewBox="0 0 108 108"' in xml
            variant = Path(temp) / f"Normal-{name}.svg"
            variant.write_text(xml.replace('viewBox="0 0 108 108"',
                f'viewBox="{inset:.10f} {inset:.10f} {extent:.10f} {extent:.10f}"', 1),
                encoding="utf-8")
            enlarged[name] = render(variant, Path(temp) / f"Normal-{name}.png")
    bg, round_fg = layers["Background"], layers["Foreground"]
    fg = enlarged["Foreground"]
    def white_alpha(image):
        result = Image.new("RGBA", image.size, "white")
        result.putalpha(image.getchannel("A"))
        return result
    mono = white_alpha(enlarged["Monochrome"])
    round_mono = white_alpha(layers["Monochrome"])
    assert bg.getchannel("A").getextrema() == (255, 255), "Background must be opaque"
    crop = Image.alpha_composite(bg, fg).crop((180,180,900,900))
    round_crop = Image.alpha_composite(bg, round_fg).crop((180,180,900,900))
    for density, factor in DENSITIES.items():
        dest = android / "res" / f"mipmap-{density}"
        dest.mkdir(parents=True, exist_ok=True)
        size = int(108 * factor)
        legacy = int(48 * factor)
        bg.resize((size,size), RESAMPLE).save(dest/"ic_launcher_background.png", optimize=True)
        save_webp(fg.resize((size,size), RESAMPLE), dest/"ic_launcher_foreground.webp")
        mono.resize((size,size), RESAMPLE).save(dest/"ic_launcher_monochrome.png", optimize=True)
        save_webp(round_fg.resize((size,size), RESAMPLE), dest/"ic_launcher_round_foreground.webp")
        round_mono.resize((size,size), RESAMPLE).save(dest/"ic_launcher_round_monochrome.png", optimize=True)
        save_webp(original.resize((legacy,legacy), RESAMPLE), dest/"ic_launcher.webp")
        save_webp(circle(round_crop).resize((legacy,legacy), RESAMPLE), dest/"ic_launcher_round.webp")
    # Play Store assets are square and opaque; the store supplies its own mask.
    crop.resize((512,512), RESAMPLE).convert("RGB").save(android/"ic_launcher-playstore.png", optimize=True)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root",type=Path, default=Path(__file__).resolve().parents[1])
    generate(parser.parse_args().root.resolve())
