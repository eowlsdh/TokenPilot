#!/usr/bin/env python3
"""Compose the README screenshot from the Ledger renders in docs/assets.

The inputs are DEBUG renders of fixture data, never a real account:
    TokenMonitor --render-ledger build/render --language en
    ledger-board-showcase-{dark,light}.png  -> docs/assets/ledger-board-{dark,light}.png
    ledger-providers-dark.png               -> docs/assets/ledger-inspector-providers-dark.png
"""

from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter


ASSETS = Path(__file__).resolve().parent.parent / "docs" / "assets"
OUTPUT = ASSETS / "readme-screenshot.png"

# Renders are 2x. The ground is the app icon's plate; a window casts one soft shadow and nothing glows.
SCALE = 2
GROUND = (0xE9, 0xE9, 0xEC)
MARGIN = 48 * SCALE
GAP = 40 * SCALE
RADIUS = 10 * SCALE
INSPECTOR_CUT = 1024


def rounded(size: tuple[int, int]) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=RADIUS, fill=255)
    return mask


def place(canvas: Image.Image, window: Image.Image, x: int, y: int) -> None:
    mask = rounded(window.size)
    shadow = Image.new("L", canvas.size, 0)
    shadow.paste(mask, (x, y + 6 * SCALE))
    shadow = shadow.filter(ImageFilter.GaussianBlur(12 * SCALE)).point(lambda value: value * 22 // 100)
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(window, (x, y), mask)


def main() -> None:
    names = ("ledger-board-dark.png", "ledger-board-light.png", "ledger-inspector-providers-dark.png")
    dark, light, inspector = (Image.open(ASSETS / name).convert("RGB") for name in names)
    boards_height = dark.height
    # Cut below "Check all", then as tall as the boards, so the three read as one row.
    inspector = inspector.crop((0, 0, inspector.width, INSPECTOR_CUT))
    inspector = inspector.resize((inspector.width * boards_height // INSPECTOR_CUT, boards_height), Image.Resampling.LANCZOS)
    windows = (dark, light, inspector)
    width = MARGIN * 2 + GAP * (len(windows) - 1) + sum(window.width for window in windows)
    canvas = Image.new("RGB", (width, MARGIN * 2 + boards_height), GROUND)
    x = MARGIN
    for window in windows:
        place(canvas, window, x, MARGIN)
        x += window.width + GAP
    canvas.save(OUTPUT, format="PNG", optimize=True)
    print(f"Generated {OUTPUT.name} ({canvas.width}x{canvas.height})")


if __name__ == "__main__":
    main()
