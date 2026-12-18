"""Draws the Testora Pro logo and exports every Android, web and in-app image.

Run from the project root:  python tool/make_logo.py
Needs Pillow (pip install pillow).

The mark: a white game controller whose buttons are a check mark. Play the
game, finish the task.
"""

import math
import os

from PIL import Image, ImageDraw

GREEN_TOP = (34, 166, 108)
GREEN_BOTTOM = (12, 92, 60)
WHITE = (255, 255, 255, 255)
DARK = (12, 92, 60, 255)
CHECK = (245, 150, 0, 255)

S = 4096  # drawing size; every export is scaled down from this


def background():
    ramp = Image.linear_gradient("L").resize((S, S), Image.BICUBIC)
    top = Image.new("RGB", (S, S), GREEN_TOP)
    bottom = Image.new("RGB", (S, S), GREEN_BOTTOM)
    return Image.composite(bottom, top, ramp).convert("RGBA")


def bezier(p0, p1, p2, p3, n=80):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append(
            tuple(
                u**3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t**3 * d
                for a, b, c, d in zip(p0, p1, p2, p3)
            )
        )
    return out


def stroke(draw, points, width, fill):
    """A line with round ends and corners."""
    r = width / 2
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        nx, ny = -(y1 - y0) / length * r, (x1 - x0) / length * r
        draw.polygon(
            [(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)],
            fill=fill,
        )
    for x, y in points:
        draw.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def mark(width, body=WHITE, pad=DARK, check=CHECK):
    """The controller on a transparent canvas, `width` (0 to 1) wide."""
    image = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    k = S * width / 2

    def at(x, y):  # x: -1..1; y is shifted so the shape is centred
        return (S / 2 + x * k, S / 2 + (y - 0.10) * k)

    right = (
        [(0, -0.50), (0.45, -0.50)]
        + bezier((0.45, -0.50), (0.78, -0.50), (0.86, -0.24), (0.92, 0.05))
        + bezier((0.92, 0.05), (0.99, 0.38), (1.06, 0.69), (0.80, 0.70))
        + bezier((0.80, 0.70), (0.60, 0.71), (0.53, 0.37), (0.34, 0.37))
        + [(0, 0.37)]
    )
    outline = right + [(-x, y) for x, y in reversed(right)]
    draw.polygon([at(x, y) for x, y in outline], fill=body)

    stroke(draw, [at(-0.63, -0.07), at(-0.25, -0.07)], 0.145 * k, pad)
    stroke(draw, [at(-0.44, -0.26), at(-0.44, 0.12)], 0.145 * k, pad)
    stroke(draw, [at(0.20, -0.06), at(0.37, 0.11), at(0.68, -0.23)], 0.165 * k, check)
    return image


def square(width):
    image = background()
    image.alpha_composite(mark(width))
    return image


def rounded(width):
    image = square(width)
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=0.225 * S, fill=255)
    image.putalpha(mask)
    return image


def save(image, path, size):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(path, optimize=True)
    print(path, size)


def main():
    icon = rounded(0.70)
    save(icon, "branding/logo.png", 1024)
    save(square(0.70), "branding/logo-square.png", 1024)
    save(mark(0.94), "assets/logo_mark.png", 512)

    # Android: old-style icons, and adaptive layers on a 108dp canvas where
    # only the middle 66dp is sure to be visible.
    res = "android/app/src/main/res"
    foreground = mark(0.50)
    clear = (0, 0, 0, 0)
    themed = mark(0.50, pad=clear, check=clear)
    for name, dp in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        folder = f"{res}/mipmap-{name}"
        save(icon, f"{folder}/ic_launcher.png", int(48 * dp))
        save(foreground, f"{folder}/ic_launcher_foreground.png", int(108 * dp))
        save(themed, f"{folder}/ic_launcher_monochrome.png", int(108 * dp))

    # Web: maskable icons may be cropped to a circle.
    maskable = square(0.60)
    for size in (192, 512):
        save(icon, f"web/icons/Icon-{size}.png", size)
        save(maskable, f"web/icons/Icon-maskable-{size}.png", size)
    save(square(0.70), "web/icons/apple-touch-icon.png", 180)
    save(rounded(0.82), "web/favicon.png", 64)


if __name__ == "__main__":
    main()
