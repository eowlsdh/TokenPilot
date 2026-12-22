#!/usr/bin/env python3
"""Compose TokenPilot showcase graphics for the GitHub README from rendered DEBUG PNGs."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "docs" / "assets"
OVERVIEW_DARK = ASSETS / "ledger-board-dark.png"
OVERVIEW_LIGHT = ASSETS / "ledger-board-light.png"
INSPECTOR_DARK = ASSETS / "ledger-inspector-providers-dark.png"
OUTPUT = ASSETS / "readme-screenshot.png"


def rounded_card(img: Image.Image, radius: int = 24) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle((0, 0, img.size[0], img.size[1]), radius=radius, fill=255)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img.convert("RGBA"), (0, 0), mask)
    return out


def paste_with_shadow(canvas: Image.Image, card: Image.Image, xy: tuple[int, int]) -> None:
    x, y = xy
    pad = 40
    shadow = Image.new("RGBA", (card.width + pad * 2, card.height + pad * 2), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.rounded_rectangle(
        (pad, pad + 14, pad + card.width, pad + card.height + 14),
        radius=24,
        fill=(0, 0, 0, 145),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    canvas.alpha_composite(shadow, (x - pad, y - pad))
    canvas.alpha_composite(card, (x, y))


def load_font(size: int, bold: bool = False):
    candidates = [
        "/System/Library/Fonts/SFNSRounded.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
    ]
    for path in candidates:
        if Path(path).exists():
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default()


def main() -> None:
    width, height = 1440, 760
    canvas = Image.new("RGBA", (width, height), (11, 13, 18, 255))

    # Subtle obsidian studio gradient backdrop with soft top-center glow
    bg = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bg)
    for py in range(height):
        t = py / max(height - 1, 1)
        r = int(11 + 7 * t)
        g = int(13 + 9 * t)
        b = int(19 + 11 * t)
        draw.line([(0, py), (width, py)], fill=(r, g, b, 255))
    canvas = Image.alpha_composite(canvas, bg)

    glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    gdraw.ellipse((420, -140, 1020, 320), fill=(56, 189, 248, 28))
    gdraw.ellipse((80, 360, 560, 860), fill=(16, 185, 129, 22))
    glow = glow.filter(ImageFilter.GaussianBlur(90))
    canvas = Image.alpha_composite(canvas, glow)

    title_font = load_font(30, bold=True)
    sub_font = load_font(16, bold=False)
    cap_font = load_font(13, bold=True)

    tdraw = ImageDraw.Draw(canvas)
    tdraw.text((64, 34), "TokenPilot", font=title_font, fill=(245, 247, 250, 255))
    tdraw.text(
        (236, 45),
        "Local-first AI quota ledger for the macOS menu bar",
        font=sub_font,
        fill=(156, 166, 184, 255),
    )

    panels = [
        ("BOARD · DARK", OVERVIEW_DARK),
        ("BOARD · LIGHT", OVERVIEW_LIGHT),
        ("PROVIDERS · INSPECTOR", INSPECTOR_DARK),
    ]

    card_w = 410
    gap = 41
    start_x = (width - (card_w * 3 + gap * 2)) // 2
    card_y = 114

    for idx, (label, path) in enumerate(panels):
        raw = Image.open(path).convert("RGBA")
        scale_h = int(raw.height * (card_w / raw.width))
        resized = raw.resize((card_w, scale_h), Image.Resampling.LANCZOS)
        card = rounded_card(resized, radius=20)
        x = start_x + idx * (card_w + gap)

        tdraw.text((x + 6, card_y - 24), label, font=cap_font, fill=(138, 148, 168, 255))
        paste_with_shadow(canvas, card, (x, card_y))

    canvas.convert("RGB").save(OUTPUT, format="PNG", optimize=True)
    print(f"Generated {OUTPUT} ({width}x{height})")


if __name__ == "__main__":
    main()
