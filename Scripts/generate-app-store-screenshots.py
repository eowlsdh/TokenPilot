#!/usr/bin/env python3
"""Compose draft App Store screenshots from the debug renderer. Fixture data only.

    swift build --build-system native
    OUT="$(swift build --build-system native --show-bin-path)"; APP=build/app-store/nologo; mkdir -p $APP
    cp "$OUT/TokenMonitor" $APP/ && ditto "$OUT/TokenMonitor_TokenApp.bundle" $APP/TokenMonitor_TokenApp.bundle
    find $APP -name 'ProviderMark-*' -delete  # the App Store build has no other company's logo
    BIN="$PWD/$APP/TokenMonitor"
    for l in en ko; do for look in "" --light; do
      "$BIN" --render-ledger build/app-store/raw/board-$l $look --language $l
      "$BIN" --render-ledger build/app-store/raw/expanded-$l $look --language $l --expanded
    done; for tab in providers menuBar; do
      TOKENPILOT_UI_TESTING=1 TOKENPILOT_DEBUG_SCENARIO=claudeOfficialFresh TOKENPILOT_DEBUG_LANGUAGE=$l \\
      TOKENPILOT_DEBUG_APPEARANCE=light TOKENPILOT_DEBUG_INSPECTOR_TAB=$tab \\
      TOKENPILOT_DEBUG_RENDER_PNG=build/app-store/raw/$tab-$l-light.png "$BIN"
    done; done
    python3 Scripts/generate-app-store-screenshots.py

Writes build/app-store/<number>-<language>.png. The Inspector pages go through a real window, because
--render-ledger draws stand-ins for switches and pickers.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent.parent / "build" / "app-store"
RAW = HERE / "raw"

# Renders are 2x. The same plate and single soft shadow as the README image.
SIZE = (2560, 1600)
SCALE = 2
GROUND, INK, MUTED = (0xE9, 0xE9, 0xEC), (0x1C, 0x1C, 0x1E), (0x5A, 0x5A, 0x60)
GAP = 40 * SCALE

CAPTIONS = {
    "en": [
        ("See what's left before you run out", "The tightest limit first, then one row for each assistant."),
        ("Every number says where it came from", "Reported by the provider, read from local activity, or estimated."),
        ("You choose what it reads", "Prompts and responses are never stored. No account, no telemetry."),
        ("Set up the menu bar your way", "One item or several, as wide or as narrow as you like."),
    ],
    "ko": [
        ("한도가 끊기기 전에 확인하세요", "가장 빡빡한 한도가 먼저, 그 아래 도구마다 한 줄씩."),
        ("숫자마다 출처를 함께 보여 줍니다", "공급자가 알려 준 값, 로컬 활동, 추정치를 구분합니다."),
        ("무엇을 읽을지 직접 고릅니다", "프롬프트와 응답은 저장하지 않습니다. 계정도 텔레메트리도 없습니다."),
        ("메뉴바를 원하는 모양으로", "하나로 묶거나 나누고, 너비도 고를 수 있습니다."),
    ],
}


def font(language: str, size: int, bold: bool) -> ImageFont.FreeTypeFont:
    if language == "ko":
        return ImageFont.truetype("/System/Library/Fonts/AppleSDGothicNeo.ttc", size, index=6 if bold else 2)
    face = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", size)
    weight = 650 if bold else 420
    face.set_variation_by_axes(
        [weight if axis["name"] in (b"Weight", "Weight") else axis["default"] for axis in face.get_variation_axes()]
    )
    return face


def place(canvas: Image.Image, window: Image.Image, x: int, y: int) -> None:
    mask = Image.new("L", window.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, window.width - 1, window.height - 1), radius=10 * SCALE, fill=255)
    shadow = Image.new("L", canvas.size, 0)
    shadow.paste(mask, (x, y + 6 * SCALE))
    shadow = shadow.filter(ImageFilter.GaussianBlur(12 * SCALE)).point(lambda value: value * 22 // 100)
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(window, (x, y), mask)


for language, captions in CAPTIONS.items():
    board, expanded = RAW / f"board-{language}", RAW / f"expanded-{language}"
    slides = [
        [board / "ledger-board-showcase-dark.png", board / "ledger-board-showcase-light.png"],
        [expanded / "ledger-board-showcase-dark.png", expanded / "ledger-board-showcase-light.png"],
        [RAW / f"providers-{language}-light.png"],
        [RAW / f"menuBar-{language}-light.png"],
    ]
    for number, ((title, subtitle), files) in enumerate(zip(captions, slides), 1):
        windows = [Image.open(file).convert("RGB") for file in files]
        canvas = Image.new("RGB", SIZE, GROUND)
        x = (SIZE[0] - sum(window.width for window in windows) - GAP * (len(windows) - 1)) // 2
        draw = ImageDraw.Draw(canvas)
        draw.text((x, 150), title, font=font(language, 92, True), fill=INK)
        draw.text((x, 278), subtitle, font=font(language, 42, False), fill=MUTED)
        for window in windows:
            place(canvas, window, x, 430)
            x += window.width + GAP
        output = HERE / f"{number}-{language}.png"
        canvas.save(output, optimize=True)
        print(f"Generated {output.name} ({canvas.width}x{canvas.height})")
