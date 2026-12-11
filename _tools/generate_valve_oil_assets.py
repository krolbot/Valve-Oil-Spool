"""Regenerate VO Spool launcher artwork from the Valve Oil oil-can mark.

Requires Pillow for offline artwork generation only (not an app dependency).
Source: Valve Oil ui/src/components/Logo.tsx; original repository license retained.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
INK = '#f0f0f0'
AMBER = '#f2b05a'
PAGE = '#0b0f15'


def icon(size, adaptive=False):
    scale = 4
    image = Image.new('RGBA', (size * scale, size * scale), (0, 0, 0, 0) if adaptive else PAGE)
    draw = ImageDraw.Draw(image)
    # The complete mark stays inside the adaptive icon's central safe zone.
    k = size * scale / (820 if adaptive else 600)
    ox, oy = size * scale / 2 - 100 * k, size * scale / 2 - 244 * k

    def box(coords):
        x1, y1, x2, y2 = coords
        return (ox + x1*k, oy + y1*k, ox + x2*k, oy + y2*k)

    draw.rectangle(box((0, 150, 200, 340)), fill=INK)
    draw.ellipse(box((0, 308, 200, 372)), fill=INK)
    for y in [190, 300]:
        draw.arc(box((0, y-15, 200, y+30)), 0, 180, fill=AMBER, width=max(1, round(7*k)))
    draw.ellipse(box((0, 118, 200, 182)), fill=AMBER)
    draw.ellipse(box((66, 139, 134, 161)), fill='#e39a3e')
    draw.rectangle(box((86, 70, 114, 152)), fill=INK)
    draw.rectangle(box((38, 34, 162, 72)), fill='#a93c4b')
    draw.ellipse(box((38, 53, 162, 91)), fill='#a93c4b')
    draw.ellipse(box((38, 15, 162, 53)), fill='#c84a5a')
    draw.polygon([(ox+x*k, oy+y*k) for x,y in [(100,392),(126,431),(130,444),(122,465),(100,474),(78,465),(70,444),(74,431)]], fill=AMBER)
    return image.resize((size,size), Image.Resampling.LANCZOS)


if __name__ == '__main__':
    for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
        folder = ROOT / f'android/app/src/main/res/mipmap-{density}'
        icon(size).save(folder / 'ic_launcher.png')
        icon(round(size * 108 / 48), adaptive=True).save(folder / 'ic_launcher_foreground.png')
    for locale in ['ru-RU','en-US']:
        icon(512).save(ROOT / f'fastlane/metadata/android/{locale}/images/icon.png')
    print('Generated launcher/adaptive and store icons; no device access.')
