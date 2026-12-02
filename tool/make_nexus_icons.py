"""Generate Nexus platform icons from the brand kit (requires Pillow)."""

import argparse
import os
from pathlib import Path

from PIL import Image

from make_dev_icons import windows as write_dev_icon

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / 'docs/branding'
WINDOWS = ROOT / 'windows/runner/resources'
EXTENSION = ROOT / 'browser_extension/icons'


def brand_frames(sizes):
    with Image.open(BRAND / 'nexus-icon.png') as image:
        master = image.convert('RGBA')
    frames = []
    for size in sizes:
        if size in (16, 24, 32):
            with Image.open(BRAND / f'nexus-icon-{size}.png') as image:
                frames.append(image.convert('RGBA'))
        else:
            frames.append(master.resize((size, size), Image.Resampling.LANCZOS))
    return frames


def write_windows_icons():
    sizes = (16, 24, 32, 48, 64, 128, 256)
    frames = brand_frames(sizes)
    frames[-1].save(
        WINDOWS / 'app_icon.ico',
        sizes=[(size, size) for size in sizes],
        append_images=frames[:-1],
    )
    os.chdir(ROOT)  # The upstream Windows badge helper uses repository paths.
    write_dev_icon()


def write_web_icons():
    web = ROOT / 'web'
    favicon, demo, icon_192, icon_512 = brand_frames((32, 128, 192, 512))
    favicon.save(web / 'favicon.png', optimize=True)
    icon_192.save(ROOT / 'site/icon.png', optimize=True)
    for size, icon in [(192, icon_192), (512, icon_512)]:
        icon.save(web / f'icons/Icon-{size}.png', optimize=True)
        # Keep the artwork inside the circular safe zone of a maskable icon.
        edge = round(size * .55)
        offset = (size - edge) // 2
        maskable = Image.new('RGBA', (size, size), '#0A1915')
        maskable.alpha_composite(
            icon.resize((edge, edge), Image.Resampling.LANCZOS), (offset, offset)
        )
        maskable.convert('RGB').save(web / f'icons/Icon-maskable-{size}.png', optimize=True)

    site_assets = ROOT / 'site/assets'
    (site_assets / 'logo.svg').write_bytes((BRAND / 'nexus-icon.svg').read_bytes())
    demo.save(site_assets / 'app_icon.png', optimize=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    platform = parser.add_mutually_exclusive_group()
    platform.add_argument('--windows-only', action='store_true')
    platform.add_argument('--extension-only', action='store_true')
    platform.add_argument('--web-only', action='store_true')
    args = parser.parse_args()
    if not (args.extension_only or args.web_only):
        write_windows_icons()
    if not (args.windows_only or args.web_only):
        sizes = (16, 32, 48, 128)
        for size, frame in zip(sizes, brand_frames(sizes)):
            frame.save(EXTENSION / f'icon-{size}.png', optimize=True)
    if not (args.windows_only or args.extension_only):
        write_web_icons()


if __name__ == '__main__':
    main()
