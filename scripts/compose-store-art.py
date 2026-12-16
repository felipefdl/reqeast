"""Composes App Store art without Pixelmator: the iPhone Duo finals and the localized header assets.

The look follows the Pixelmator templates (scripts/templates/*.pxd): their background gradients,
Archivo Bold titles over Archivo Thin subtitles in the same dark ink, and a dark device bezel.
Needs a Python with Pillow; run it through scripts/compose-store-art.sh, which picks one.

    python3 scripts/compose-store-art.py duo      # screenshots/raw/duo -> screenshots/final/duo (LANGS=en,ja ...)
    python3 scripts/compose-store-art.py header   # assets/app-store/header/<fastlane locale>.png (LANGS too)
"""
import json
import math
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

SCRIPTS = Path(__file__).resolve().parent
PROJECT = SCRIPTS.parent
RAW_DIR = PROJECT / "screenshots" / "raw" / "duo"
FINAL_DIR = PROJECT / "screenshots" / "final" / "duo"
HEADER_DIR = PROJECT / "assets" / "app-store" / "header"
TITLES = SCRIPTS / "screenshot-titles.json"
LANGS = ["en", "zh-Hans", "zh-Hant", "ja", "fr", "pt-BR", "es", "ko", "de"]
FASTLANE_LOCALES = {"en": "en-US", "de": "de-DE", "es": "es-ES", "fr": "fr-FR", "ja": "ja", "ko": "ko", "pt-BR": "pt-BR", "zh-Hans": "zh-Hans", "zh-Hant": "zh-Hant"}

ARCHIVO = SCRIPTS / "fonts" / "Archivo[wdth,wght].ttf"  # the templates' typeface (SIL OFL, scripts/fonts/OFL.txt)
SYSTEM_FONTS = Path("/System/Library/Fonts")
MONO = SYSTEM_FONTS / "Menlo.ttc"
INK = (28, 21, 21)  # the templates' text color

# Template gradients: first stop, last stop. The last stop sits toward the top left (ANGLE, y down).
BLUE = ((58, 139, 255), (114, 255, 191))
GREEN = ((0, 159, 52), (122, 255, 80))
PINK = ((255, 49, 119), (255, 138, 46))
ANGLE = 225

OUTER = (1398, 2034)  # folded: outer display, portrait
INNER = (2853, 2007)  # unfolded: inner display, wide

# Final slot, raw scene, background. Slot colors follow the iPhone set (01 blue, protocol menu green).
DUO_SLOTS = [
    ("01", "01_ProjectSidebar", BLUE),
    ("02", "02_HttpRequest", PINK),
    ("03", "03_ProtocolMenu", GREEN),
    ("04", "04_SocketView", BLUE),
]


def cjk_fonts():
    """Bold and light faces per CJK locale; Archivo has no CJK glyphs."""
    def one(pattern):
        hits = sorted(SYSTEM_FONTS.glob(pattern))
        if len(hits) != 1:
            sys.exit(f"expected one system font matching {pattern}, found {[h.name for h in hits]}")
        return hits[0]

    return {
        "ja": ((one("* W7.ttc"), 0), (one("* W3.ttc"), 0)),  # Hiragino Sans
        "zh-Hans": ((SYSTEM_FONTS / "Hiragino Sans GB.ttc", 2), (SYSTEM_FONTS / "Hiragino Sans GB.ttc", 0)),
        "zh-Hant": ((SYSTEM_FONTS / "STHeiti Medium.ttc", 0), (SYSTEM_FONTS / "STHeiti Light.ttc", 0)),  # Heiti TC
        "ko": ((SYSTEM_FONTS / "AppleSDGothicNeo.ttc", 6), (SYSTEM_FONTS / "AppleSDGothicNeo.ttc", 8)),
    }


CJK = cjk_fonts()


def face(lang, bold, size):
    if lang in CJK:
        path, index = CJK[lang][0 if bold else 1]
        return ImageFont.truetype(str(path), size, index=index)
    font = ImageFont.truetype(str(ARCHIVO), size)
    font.set_variation_by_name("Bold" if bold else "Thin")
    return font


def check_glyphs(font, text, where):
    """Refuses text the font draws as missing-glyph boxes."""
    def drawn(ch):
        mask = font.getmask(ch)
        return mask.size, bytes(mask)

    blank = drawn("\U0010fffd")
    absent = sorted({ch for ch in text if not ch.isspace() and drawn(ch) == blank})
    if absent:
        sys.exit(f"{where}: {font.getname()} has no glyph for {''.join(absent)!r}")


def fit_text(draw, text, lang, bold, size, max_width, where):
    """The largest face up to `size` that draws `text` within `max_width`."""
    while True:
        font = face(lang, bold, size)
        if draw.textlength(text, font=font) <= max_width:
            check_glyphs(font, text, where)
            return font
        size -= 2


def gradient(size, stops):
    w, h = size
    gw = 96
    gh = max(2, round(gw * h / w))
    dx, dy = math.cos(math.radians(ANGLE)), math.sin(math.radians(ANGLE))
    corners = [x * dx + y * dy for x in (0, w) for y in (0, h)]
    lo, span = min(corners), max(corners) - min(corners)
    first, last = stops
    pixels = []
    for j in range(gh):
        for i in range(gw):
            t = (((i + 0.5) * w / gw) * dx + ((j + 0.5) * h / gh) * dy - lo) / span
            pixels.append(tuple(round(a + (b - a) * t) for a, b in zip(first, last)))
    tile = Image.new("RGB", (gw, gh))
    tile.putdata(pixels)
    return tile.resize(size, Image.Resampling.BICUBIC)


def rounded(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius, fill=255)
    return mask


def compose_duo(lang, slot, scene, stops, copy):
    raw_path = RAW_DIR / lang / f"{scene}.png"
    size = OUTER if slot == "01" else INNER
    screen = Image.open(raw_path).convert("RGB")
    if screen.size != size:
        sys.exit(f"{raw_path}: {screen.width}x{screen.height}, expected {size[0]}x{size[1]}")

    w, h = size
    folded = w < h
    unit = min(w, h) / 1398  # bezel and radius scale relative to the folded width
    canvas = gradient(size, stops)
    draw = ImageDraw.Draw(canvas)
    where = f"duo/{lang}/{slot}"

    # Type sizes and rhythm from the templates: iPhone plate for the folded shot, iPad plate for the open one.
    title_size, sub_size, title_y, sub_y, device_top = (88, 78, 150, 262, 372) if folded else (96, 80, 118, 230, 340)
    margin = round(w * 0.06)
    title_font = fit_text(draw, copy["title"], lang, True, title_size, w - 2 * margin, where + " title")
    sub_font = fit_text(draw, copy["subtitle"], lang, False, sub_size, w - 2 * margin, where + " subtitle")
    draw.text((w / 2, title_y), copy["title"], font=title_font, fill=INK, anchor="mm")
    draw.text((w / 2, sub_y), copy["subtitle"], font=sub_font, fill=INK, anchor="mm")

    bezel = round(26 * unit)
    if folded:
        # Fill the width between the text margins and let the device run off the bottom edge, like the iPhone plates.
        scale = (w - 2 * margin - 2 * bezel) / screen.width
    else:
        scale = (h - device_top - round(90 * unit) - 2 * bezel) / screen.height
    screen = screen.resize((round(screen.width * scale), round(screen.height * scale)), Image.Resampling.LANCZOS)
    screen_radius = round(118 * unit * scale)
    body_size = (screen.width + 2 * bezel, screen.height + 2 * bezel)
    body_radius = screen_radius + bezel
    x = (w - body_size[0]) // 2

    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    offset = round(24 * unit)
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x + offset // 2, device_top + offset, x + body_size[0] + offset // 2, device_top + body_size[1] + offset),
        body_radius, fill=(0, 0, 0, 120),
    )
    canvas = Image.alpha_composite(canvas.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(40 * unit))).convert("RGB")

    body = Image.new("RGB", body_size, (8, 8, 9))
    ImageDraw.Draw(body).rounded_rectangle(
        (0, 0, body_size[0] - 1, body_size[1] - 1), body_radius, outline=(92, 92, 96), width=max(3, round(5 * unit))
    )
    body.paste(screen, (bezel, bezel), rounded(screen.size, screen_radius))
    canvas.paste(body, (x, device_top), rounded(body_size, body_radius))

    out = FINAL_DIR / lang / f"{slot}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out)
    return out


def selected_langs():
    return [lang for lang in os.environ.get("LANGS", ",".join(LANGS)).split(",") if lang]


def compose_duo_all():
    titles = json.loads(TITLES.read_text())["duo"]
    for lang in selected_langs():
        for slot, scene, stops in DUO_SLOTS:
            print(f"  {compose_duo(lang, slot, scene, stops, titles[slot][lang]).relative_to(PROJECT)}")


# Header chips: (y, text size, [(label, value), ...]), each row centered. The two rows nearest the headline
# fit the tightest crop (search results, about 2180x1450 around the safe area); the rows beyond them show in
# the wider header crop and in full-canvas placements. The band below the last row stays empty for the
# store's own overlay. Hosts are example.com only.
CHIP_ROWS = [
    (30, 46, [("GET /v1/forecast", "200 OK"), ("WS wss://chat.example.com/live", "connected"), ("UDP sensors.example.com:9999", "48 B")]),
    (245, 46, [("POST /v1/charges", "201 Created"), ("SSE /events", "event: tick"), ("TCP gateway.example.com:4242", "open")]),
    (455, 50, [("gRPC Greeter/SayHello", "OK"), ("PUT /v1/alerts/42", "204 No Content")]),
    (1700, 50, [("GET api.example.com/weather", "200 OK"), ("TLS iot.example.com:8883", "38 ms")]),
    (1915, 46, [("DELETE /v1/sessions/7", "204"), ("WS ping", "12 ms"), ("SSE /stream", "3 events")]),
    (2130, 46, [("gRPC Telemetry/Stream", "streaming"), ("PATCH /v1/users/me", "200 OK"), ("UDP :5353", "64 B")]),
]


def chip(text_size, label, value):
    label_font = ImageFont.truetype(str(MONO), text_size)
    value_font = ImageFont.truetype(str(MONO), text_size, index=1)
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    pad, gap, dot = round(text_size * 0.75), round(text_size * 0.7), round(text_size * 0.42)
    label_w, value_w = probe.textlength(label, font=label_font), probe.textlength(value, font=value_font)
    size = (round(pad + dot + gap * 0.6 + label_w + gap + value_w + pad), round(text_size * 2.3))
    pill = Image.new("RGBA", size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(pill)
    draw.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), size[1] // 2, fill=(255, 255, 255, 236))
    mid = size[1] / 2
    draw.ellipse((pad, mid - dot / 2, pad + dot, mid + dot / 2), fill=(52, 199, 89))
    x = pad + dot + gap * 0.6
    draw.text((x, mid), label, font=label_font, fill=(52, 46, 46), anchor="lm")
    draw.text((x + label_w + gap, mid), value, font=value_font, fill=(0, 98, 214), anchor="lm")
    return pill


def header_background():
    """Gradient, glow and chips: the same for every locale."""
    canvas = gradient(HEADER_SIZE, BLUE).convert("RGBA")
    cx, cy = SAFE[0] + SAFE[2] // 2, SAFE[1] + SAFE[3] // 2

    glow = Image.new("RGBA", HEADER_SIZE, (210, 255, 236, 0))  # same color at zero alpha, so the blur does not darken the edge
    ImageDraw.Draw(glow).ellipse((cx - 1000, cy - 700, cx + 1000, cy + 700), fill=(210, 255, 236, 150))
    canvas = Image.alpha_composite(canvas, glow.filter(ImageFilter.GaussianBlur(330)))

    for y, text_size, entries in CHIP_ROWS:
        pills = [chip(text_size, label, value) for label, value in entries]
        gap = round(text_size * 1.5)
        x = cx - (sum(pill.width for pill in pills) + gap * (len(pills) - 1)) // 2
        for pill in pills:
            shadow = Image.new("RGBA", HEADER_SIZE, (0, 0, 0, 0))
            ImageDraw.Draw(shadow).rounded_rectangle((x + 10, y + 26, x + pill.width + 10, y + pill.height + 26), pill.height // 2, fill=(0, 40, 110, 110))
            canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(30)))
            canvas.alpha_composite(pill, (x, y))
            x += pill.width + gap
    return canvas.convert("RGB")


# The 5244x2950 creative asset (product page header and search results) for the app on every device, one per locale.
# Apple crops it per device, so the headline and subtitle stay inside the art safe area (x, y, width, height);
# the chips around it are auxiliary art.
HEADER_SIZE = (5244, 2950)
SAFE = (1921, 660, 1402, 962)


def compose_header(background, lang, copy):
    """Two headline lines over the subtitle, centered as one block in the safe area."""
    canvas = background.copy()
    draw = ImageDraw.Draw(canvas)
    where = f"header/{lang}"
    lines, subtitle = copy["title"], copy["subtitle"]
    if len(lines) != 2:
        sys.exit(f"{where}: the headline needs exactly two lines, got {lines!r}")
    sx, sy, sw, sh = SAFE
    width = round(sw * 0.92)  # keep clear of the safe area edges
    longest = max(lines, key=lambda line: draw.textlength(line, font=face(lang, True, 210)))
    head_font = fit_text(draw, longest, lang, True, 210, width, where + " headline")
    check_glyphs(head_font, "".join(lines), where + " headline")
    sub_font = fit_text(draw, subtitle, lang, False, 104, width, where + " subtitle")

    # Lines sit on baselines a fixed share of the type size apart, so every script gets the same rhythm;
    # the stack's inked box is then centered in the safe area.
    center_x = sx + sw / 2
    second = round(head_font.size * 1.12)
    stack = [
        (lines[0], head_font, 0),
        (lines[1], head_font, second),
        (subtitle, sub_font, second + round(head_font.size * 0.32 + sub_font.size * 0.95)),
    ]
    boxes = [draw.textbbox((center_x, baseline), text, font=font, anchor="ms") for text, font, baseline in stack]
    upper, lower = min(box[1] for box in boxes), max(box[3] for box in boxes)
    shift = sy + (sh - (lower - upper)) / 2 - upper
    for (text, font, baseline), (left, top, right, bottom) in zip(stack, boxes):
        if left < sx or right > sx + sw or top + shift < sy or bottom + shift > sy + sh:
            sys.exit(f"{where}: {text!r} leaves the safe area")
        draw.text((center_x, baseline + shift), text, font=font, fill=INK, anchor="ms")

    out = HEADER_DIR / f"{FASTLANE_LOCALES[lang]}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out)
    return out


def compose_header_all():
    titles = json.loads(TITLES.read_text())["header"]
    background = header_background()
    for lang in selected_langs():
        print(f"  {compose_header(background, lang, titles[lang]).relative_to(PROJECT)}")


if __name__ == "__main__":
    jobs = {"duo": compose_duo_all, "header": compose_header_all}
    targets = sys.argv[1:] or ["duo"]
    unknown = [t for t in targets if t not in jobs]
    if unknown:
        sys.exit(f"unknown target {unknown}; use: duo, header")
    for target in targets:
        jobs[target]()
