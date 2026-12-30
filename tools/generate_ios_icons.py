# -*- coding: utf-8 -*-
"""Generate the iOS app icon set and launch images (pure shapes, no fonts).

Usage: python tools/generate_ios_icons.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ICON_DIR = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
LAUNCH_DIR = ROOT / "ios" / "Runner" / "Assets.xcassets" / "LaunchImage.imageset"

S = 1024
C1 = np.array([30, 174, 121], dtype=np.float32)   # #1EAE79
C2 = np.array([11, 99, 72], dtype=np.float32)     # #0B6348


def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius=radius, fill=255)
    return mask


def build_master():
    # Diagonal emerald gradient background.
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    t = (yy / (S - 1) * 0.72 + xx / (S - 1) * 0.28)
    t = np.clip(t, 0, 1)[..., None]
    arr = (C1 * (1 - t) + C2 * t).astype(np.uint8)
    img = Image.fromarray(arr, "RGB").convert("RGBA")

    # Soft decorative glow circles.
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([610, -260, 1260, 390], fill=(255, 255, 255, 26))
    gd.ellipse([-280, 640, 300, 1220], fill=(255, 255, 255, 18))
    glow = glow.filter(ImageFilter.GaussianBlur(60))
    img = Image.alpha_composite(img, glow)

    # Back card (slightly offset, translucent).
    back = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(back)
    bd.rounded_rectangle([246, 228, 826, 808], radius=92, fill=(255, 255, 255, 70))
    img = Image.alpha_composite(img, back)

    # Front card shadow.
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([205, 222, 805, 822], radius=96, fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(34))
    img = Image.alpha_composite(img, shadow)

    # Front white card.
    card = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    cd.rounded_rectangle([205, 190, 805, 790], radius=96, fill=(255, 255, 255, 255))
    img = Image.alpha_composite(img, card)

    # Card content: two grey text lines and one green cloze block.
    content = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cx = ImageDraw.Draw(content)
    grey = (206, 214, 223, 255)
    cx.rounded_rectangle([286, 300, 676, 342], radius=21, fill=grey)
    cx.rounded_rectangle([286, 394, 422, 436], radius=21, fill=grey)
    cx.rounded_rectangle([452, 384, 724, 446], radius=22, fill=(30, 174, 121, 255))
    cx.rounded_rectangle([286, 496, 604, 538], radius=21, fill=grey)
    cx.rounded_rectangle([286, 590, 500, 632], radius=21, fill=(232, 238, 244, 255))
    img = Image.alpha_composite(img, content)

    # Check badge at bottom-right.
    badge_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bsd = ImageDraw.Draw(badge_shadow)
    bsd.ellipse([632, 640, 884, 892], fill=(0, 0, 0, 80))
    badge_shadow = badge_shadow.filter(ImageFilter.GaussianBlur(24))
    img = Image.alpha_composite(img, badge_shadow)

    badge = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bd2 = ImageDraw.Draw(badge)
    bd2.ellipse([636, 624, 880, 868], fill=(255, 255, 255, 255))
    img = Image.alpha_composite(img, badge)

    # Green check mark inside the badge.
    check = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    chk = ImageDraw.Draw(check)
    chk.line([(704, 748), (744, 790), (816, 706)], fill=(21, 140, 96, 255), width=30, joint="curve")
    chk.ellipse([700, 744, 708, 752], fill=(21, 140, 96, 255))
    chk.ellipse([812, 702, 820, 710], fill=(21, 140, 96, 255))
    img = Image.alpha_composite(img, check)

    return img.convert("RGB")


def save_resized(master, path: Path, size: int):
    img = master.resize((size, size), Image.LANCZOS)
    img.save(path, "PNG", optimize=True)


def make_launch(master):
    # Rounded-square mark on transparent background for the white launch screen.
    mark = master.convert("RGBA").resize((720, 720), Image.LANCZOS)
    mask = rounded_mask((720, 720), 168)
    mark.putalpha(mask)
    for scale, name in [(1, "LaunchImage.png"), (2, "LaunchImage@2x.png"), (3, "LaunchImage@3x.png")]:
        size = 180 * scale
        out = mark.resize((size, size), Image.LANCZOS)
        out.save(LAUNCH_DIR / name, "PNG", optimize=True)


def main():
    master = build_master()
    sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, px in sizes.items():
        save_resized(master, ICON_DIR / name, px)
    make_launch(master)
    print("iOS icons and launch images written.")


if __name__ == "__main__":
    main()
