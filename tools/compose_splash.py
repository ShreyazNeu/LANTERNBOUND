"""Draw the original retro Lanternbound boot identity using bundled fonts and pixels."""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import argparse, math
ap=argparse.ArgumentParser(); ap.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);ap.add_argument('--output',type=Path)
a=ap.parse_args();root=a.root
im=Image.new('RGB',(384,216),'#081622');d=ImageDraw.Draw(im)
# Quiet circular lamp halo with stepped octagonal edges.
cx=192;cy=60
for rr,col in [(47,'#0d2833'),(35,'#113541'),(24,'#1c4c50')]:
 pts=[(round(cx+math.cos(i*math.pi/4)*rr),round(cy+math.sin(i*math.pi/4)*rr)) for i in range(8)]
 d.polygon(pts,fill=col)
# Pixel-cut brass lantern from the original icon's visual vocabulary.
d.rectangle((175,25,208,30),fill='#c89b64')
d.rectangle((181,20,202,25),fill='#8a6b56')
d.rectangle((172,31,211,36),fill='#6e6652')
d.rectangle((176,37,207,80),fill='#5d5146')
d.rectangle((179,38,204,78),fill='#a36b4a')
d.rectangle((182,39,201,77),fill='#e7ad62')
d.rectangle((190,45,194,70),fill='#fff1b0')
d.rectangle((177,80,207,85),fill='#bc8c5d')
d.rectangle((170,86,213,89),fill='#695d50')
d.rectangle((175,34,179,80),fill='#f3c27a')
d.rectangle((204,34,208,80),fill='#d8a76a')
for x,y,k in [(147,54,2),(239,52,2),(155,72,1),(225,80,1),(167,21,1),(226,29,2),(180,104,1),(208,14,1)]:
 d.rectangle((x,y,x+k-1,y+k-1),fill='#6aa99e')
# Typography from the game.
title=ImageFont.truetype(str(root/'assets/ui/title.ttf'),41)
mono=ImageFont.truetype(str(root/'assets/ui/mono.ttf'),10)
def center(text,y,font,fill):
 b=d.textbbox((0,0),text,font=font); w=b[2]-b[0]
 d.text(((384-w)//2-b[0],y-b[1]),text,font=font,fill=fill)
center('LANTERNBOUND',109,title,'#eee5d2')
center('T H E  L A S T  L I G H T  B E L O W',153,mono,'#eac27a')
d.line((105,175,279,175),fill='#31505a')
d.line((170,175,214,175),fill='#5bd9ca')
center('CARRY  THE  DAWN',183,mono,'#9ebbb9')
im=im.resize((768,432),Image.Resampling.NEAREST)
out=a.output or root/'assets/splash.png';out.parent.mkdir(parents=True,exist_ok=True);im.save(out)
print(out)
