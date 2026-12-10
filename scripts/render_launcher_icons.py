"""Render the ITE Bank launcher masters. Requires Pillow."""

from math import cos, sin
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 2
CANVAS = (SIZE * SCALE, SIZE * SCALE)
OBSIDIAN = "#0B0D10"
OUT = Path(__file__).resolve().parents[1] / "assets" / "icon"


def scaled(values):
    return tuple(value * SCALE for value in values)


def metal(mask, low, high, *, brushed=False):
    """Shade the supplied mask with a lengthwise silver sheen."""
    layer = Image.new("RGB", CANVAS)
    draw = ImageDraw.Draw(layer)
    levels = ((0, 0.72), (0.30, 1), (0.53, 0.23), (0.70, 0.62), (1, 0.05))
    _, top, _, bottom = mask.getbbox()
    for y in range(top, bottom):
        position = (y - top) / max(1, bottom - top - 1)
        for (start, a), (end, b) in zip(levels, levels[1:]):
            if position <= end:
                sheen = a + (b - a) * (position - start) / (end - start)
                break
        if brushed:
            sheen += 0.025 * sin(y * 0.28) + 0.016 * cos(y * 0.79)
        sheen = max(0.0, min(1.0, sheen))
        color = tuple(round(a + (b - a) * sheen) for a, b in zip(low, high))
        draw.line((0, y, CANVAS[0] - 1, y), fill=color)
    layer.putalpha(mask)
    return layer


def emblem_mask():
    mask = Image.new("L", CANVAS)
    draw = ImageDraw.Draw(mask)

    def polygon(points, fill=255):
        draw.polygon([scaled(point) for point in points], fill=fill)

    polygon([(512, 240), (772, 391), (772, 428), (252, 428), (252, 391)])
    polygon([(512, 304), (649, 383), (375, 383)], fill=0)

    for left in (291, 658):
        polygon([
            (left, 458), (left + 75, 458), (left + 66, 480),
            (left + 66, 633), (left + 75, 653), (left, 653),
            (left + 9, 633), (left + 9, 480),
        ])

    draw.ellipse(scaled((422, 466, 602, 646)), fill=255)
    draw.ellipse(scaled((447, 491, 577, 621)), fill=0)
    for end in ((512, 517), (546, 576), (478, 576)):
        draw.line([scaled((512, 556)), scaled(end)], fill=255, width=16 * SCALE)
        x, y = end
        draw.ellipse(scaled((x - 8, y - 8, x + 8, y + 8)), fill=255)
    draw.ellipse(scaled((495, 539, 529, 573)), fill=255)

    polygon([(302, 683), (722, 683), (742, 703), (728, 729), (296, 729), (282, 703)])
    return mask


def render():
    emblem = metal(emblem_mask(), (209, 213, 219), (243, 244, 246), brushed=True)
    ring_mask = Image.new("L", CANVAS)
    ImageDraw.Draw(ring_mask).ellipse(scaled((79, 79, 945, 945)), outline=255, width=9 * SCALE)
    ring = metal(ring_mask, (54, 59, 67), (118, 124, 136))

    opaque = Image.new("RGBA", CANVAS, OBSIDIAN)
    opaque.alpha_composite(ring)
    opaque.alpha_composite(emblem)

    OUT.mkdir(parents=True, exist_ok=True)
    for name, master in (("app_icon.png", opaque.convert("RGB")), ("app_icon_foreground.png", emblem)):
        master.resize((SIZE, SIZE), Image.Resampling.LANCZOS).save(OUT / name, optimize=True)


if __name__ == "__main__":
    render()
