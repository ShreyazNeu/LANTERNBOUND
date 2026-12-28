#!/usr/bin/env python3
"""Reproduce the 1600×900 Lanternbound cover from the shipped original art.
This is a cover/poster, not a gameplay frame. No third-party imagery.
Requires Pillow. Original fonts are shipped in assets/ui with their OFL notices.
"""
from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageFont, ImageColor

ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / "assets/ui"
OUT = ROOT / "media/cover.png"
W, H = 1600, 900
INK = "#071720"
CREAM = "#eee5d2"
GOLD = "#eac27a"
TEAL = "#79d5ce"
MUTED = "#a8c4c0"
BORDER = "#395b60"


def rgb(c):
    return ImageColor.getrgb(c)


def font(name, size):
    return ImageFont.truetype(str(UI / name), size=size)


def top_text(d, xy, text, f, fill):
    # Align to the visible glyph top, independent of font ascender metrics.
    box = f.getbbox(text)
    d.text((xy[0] - box[0], xy[1] - box[1]), text, font=f, fill=fill)


def spaced(d, xy, text, f, fill, tracking):
    x, y = xy
    for ch in text:
        box = f.getbbox(ch)
        d.text((round(x - box[0]), y - box[1]), ch, font=f, fill=fill)
        x += f.getlength(ch) + tracking
    return x


def main():
    original = Image.open(UI / "title_scene.png").convert("RGB")
    # Preserve the title scene's native pixel grid; exact 3× nearest upscale,
    # modest vertical crop only, extending its unillustrated margin leftward.
    scene = original.resize((original.width * 3, original.height * 3), Image.Resampling.NEAREST)
    assert scene.size == (1440, 960), "Unexpected original title artwork size"
    scene = scene.crop((0, 24, 1440, 924))
    canvas = Image.new("RGB", (W, H), INK)
    canvas.paste(scene, (160, 0))
    canvas.paste(scene.crop((0, 0, 1, H)).resize((160, H), Image.Resampling.NEAREST), (0, 0))
    # Small reserved text-area veil only. The lighthouse, hero and original
    # sea city remain intact; no invented environment or gameplay compositing.
    veil = Image.new("RGBA", (W, H))
    shade = rgb(INK)
    for x in range(0, 1002, 3):
        a = round(44 * max(0.0, 1 - x / 1002) ** 1.35)
        ImageDraw.Draw(veil).rectangle((x, 0, min(W-1, x+2), H-1), fill=(*shade, a))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), veil).convert("RGB")
    d = ImageDraw.Draw(canvas)

    # Elegant atlas-frame treatment borrowed from the actual game's interface.
    d.rectangle((42, 42, W-43, H-43), outline=BORDER, width=2)
    for corner, dx, dy in [((42,42),1,1),((W-43,42),-1,1),((42,H-43),1,-1),((W-43,H-43),-1,-1)]:
        x,y=corner
        d.line((x,y,x+dx*29,y), fill=GOLD, width=3)
        d.line((x,y,x,y+dy*29), fill=GOLD, width=3)
        d.rectangle((x-1,y-1,x+2,y+2),fill=GOLD)

    # Sparse editorial typographic hierarchy, same project fonts/palette.
    x=108
    d.line((x,134,x+42,134),fill=TEAL,width=2)
    d.polygon([(x+56,134),(x+61,129),(x+66,134),(x+61,139)],fill=TEAL)
    spaced(d,(x+83,126),"A LANTERN IN THE DARK",font("mono.ttf",20),TEAL,3.0)

    headline = font("title.ttf", 154)
    top_text(d,(x,258),"LANTERNBOUND",headline,CREAM)
    subtitle_font=font("mono.ttf",27)
    end=spaced(d,(x+4,392),"THE LAST LIGHT BELOW",subtitle_font,GOLD,6.1)
    d.line((x+4,435,x+4+135,435),fill=GOLD,width=3)
    d.line((x+139,435,max(x+142,end-6),435),fill="#48665f",width=1)

    body=font("body.ttf",34)
    top_text(d,(x+4,480),"Six drowned districts.",body,CREAM)
    top_text(d,(x+4,528),"One final light.",body,MUTED)

    # Restrained cover classification. No score, platform or shipping claims.
    d.line((x+4,770,x+420,770),fill="#355651",width=1)
    spaced(d,(x+4,787),"AN ORIGINAL PIXEL ADVENTURE",font("mono.ttf",17),MUTED,2.2)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(OUT, "PNG", optimize=True)
    assert Image.open(OUT).size == (W,H)
    print(OUT)


if __name__=="__main__":
    main()
