"""Regenerate Nexus's in-app, Windows and Chromium icons (requires Pillow).

Run `python tool/make_nexus_icons.py` after changing the mark or palette.
BaoCode's upstream web and store assets are not generated here.
"""

import os
from pathlib import Path

from PIL import Image, ImageDraw

from make_dev_icons import windows as write_dev_icon

ROOT = Path(__file__).resolve().parents[1]
BRANDING = ROOT / 'assets/branding'
WINDOWS = ROOT / 'windows/runner/resources'
EXTENSION = ROOT / 'browser_extension/icons'

# The N's diagonal connects two terminals through a central hub.
GRID = 48
ROUTE = ((10, 39), (10, 9), (38, 39), (38, 9))
STROKE = 6
NODES = ((10, 9, 5), (24, 24, 5.5), (38, 39, 5))
TILE = '#2B3FB4'


def write_mark():
    route = ' '.join(f'{x},{y}' for x, y in ROUTE)
    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {GRID} {GRID}">',
        f'  <polyline points="{route}" fill="none" stroke="black"',
        f'      stroke-width="{STROKE}" stroke-linecap="round" stroke-linejoin="round"/>',
        *(f'  <circle cx="{x}" cy="{y}" r="{r}"/>' for x, y, r in NODES),
        '</svg>',
    ]
    (BRANDING / 'logo.svg').write_text('\n'.join(svg) + '\n', encoding='utf-8', newline='\n')


def icon(size, tile_fraction):
    # Keep the same mark at every size, with room for the platform's margins.
    scale = 8
    canvas = size * scale
    im = Image.new('RGBA', (canvas, canvas))
    draw = ImageDraw.Draw(im)
    tile = round(canvas * tile_fraction)
    inset = (canvas - tile) // 2
    draw.rounded_rectangle(
        (inset, inset, inset + tile - 1, inset + tile - 1),
        radius=round(tile * .23),
        fill=TILE,
    )

    unit = tile * .77 / GRID
    center = canvas / 2

    def point(x, y):
        return tuple(round(center + (v - GRID / 2) * unit) for v in (x, y))

    def dot(x, y, r):
        draw.ellipse((*point(x - r, y - r), *point(x + r, y + r)), fill='white')

    draw.line([point(x, y) for x, y in ROUTE], fill='white', width=round(STROKE * unit))
    for x, y in ROUTE:
        dot(x, y, STROKE / 2)
    for node in NODES:
        dot(*node)
    return im.resize((size, size), Image.Resampling.LANCZOS)


def main():
    write_mark()
    icon(128, .875).save(BRANDING / 'app_icon.png', optimize=True)
    for size in (16, 32, 48, 128):
        tile_fraction = .75 if size == 128 else 1
        icon(size, tile_fraction).save(EXTENSION / f'icon-{size}.png', optimize=True)

    sizes = (16, 24, 32, 48, 64, 128, 256)
    frames = [icon(size, .9375) for size in sizes]
    frames[-1].save(
        WINDOWS / 'app_icon.ico',
        sizes=[(size, size) for size in sizes],
        append_images=frames[:-1],
    )
    os.chdir(ROOT)  # The upstream Windows badge helper uses repository paths.
    write_dev_icon()


if __name__ == '__main__':
    main()
