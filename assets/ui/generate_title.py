#!/usr/bin/env python3
"""Seeded, entirely original pixel illustration for the game title. Pillow only."""
from PIL import Image, ImageDraw, ImageFont
from random import Random
from math import sin, pi
from pathlib import Path
R=Random(123461)
W,H=480,320
im=Image.new('RGB',(W,H));d=ImageDraw.Draw(im)
c0=(4,12,25);c1=(13,46,54)
for y in range(0,H,2):
 t=min(1,y/220)
 rgb=tuple(round(a+(b-a)*t) for a,b in zip(c0,c1))
 d.rectangle((0,y,W,y+1),fill=rgb)
# shafts of ancient lamplight, reduced pixel edges
gl=Image.new('RGBA',(W,H),(0,0,0,0));g=ImageDraw.Draw(gl)
for a,b in [(326,340),(337,353),(352,368),(365,379)]:
 g.polygon([(a,31),(b,33),(456,278),(265,278)],fill=(71,155,132,6))
im=Image.alpha_composite(im.convert('RGBA'),gl).convert('RGB');d=ImageDraw.Draw(im)
# ancient moon ring behind tower
for radius,color in [(43,'#15323d'),(38,'#26474c'),(36,'#102e37')]:
 d.ellipse((363-radius,80-radius,363+radius,80+radius),fill=color)
# submerged city skyline. Built in clear horizontal layers
for base,col,widths,offs in [(227,'#1a4046',(12,32),0),(246,'#0d3035',(14,45),8)]:
 x=180+offs
 while x<490:
  w=R.randint(*widths);h=R.randint(28,93)
  top=base-h
  d.rectangle((x,top,x+w,base),fill=col)
  for i in range(3):
   xx=x+4+i*8;yy=top+9
   if xx<x+w-2:
    d.rectangle((xx,yy,xx+2,yy+9),fill='#0c2832')
    d.rectangle((xx,yy+16,xx+2,yy+25),fill='#0c2832')
  if R.random()<.6:d.polygon([(x-2,top),(x+w//2,top-R.randint(8,17)),(x+w+2,top)],fill=col)
  x+=w+R.randint(3,9)
# huge ancient bell tower foundation, perspective and shadow
stone='#244950';shadow='#102d37';light='#3e6664';bright='#597a71';gold='#f3c277';golddeep='#b98150'
d.polygon([(310,244),(424,244),(437,260),(296,260)],fill='#16353a')
d.polygon([(317,238),(411,238),(425,245),(306,245)],fill=light)
d.rectangle((318,218,414,238),fill=stone);d.rectangle((322,220,409,223),fill=bright)
# main tower body
d.polygon([(335,133),(391,133),(405,218),(323,218)],fill=shadow)
d.polygon([(336,133),(372,133),(378,218),(324,218)],fill=stone)
d.polygon([(337,133),(342,133),(330,218),(325,218)],fill=light)
d.polygon([(370,133),(382,133),(390,218),(378,218)],fill='#183941')
# masonry randomized but authored rows
for row in range(144,217,9):
 left=335-int((row-134)*.13);right=373+int((row-134)*.06)
 d.line((left,row,right,row),fill='#183b40')
 for xx in range(left+int(R.random()*10),right,12):
  d.line((xx,row,xx-1,row+7),fill='#1b3d45')
# entrance silhouette
d.polygon([(345,217),(345,195),(350,188),(360,183),(370,189),(374,196),(374,217)],fill='#07191e')
d.line((345,216,345,197,350,189,360,183),fill=bright,width=2)
d.rectangle((355,202,365,217),fill='#172d31')
d.rectangle((358,201,362,204),fill='#cf995b')
# platform eaves and upper glazed lantern
d.polygon([(327,136),(401,136),(394,130),(334,130)],fill=light)
d.polygon([(332,130),(398,130),(395,124),(336,124)],fill=stone)
d.rectangle((339,93,391,124),fill=shadow)
for x in (343,355,369,381):
 d.rectangle((x,95,x+8,121),fill='#a67150' if x>=369 else '#e0a25e')
 d.rectangle((x+2,96,x+5,120),fill=gold)
 d.rectangle((x+3,97,x+4,120),fill='#ffe2a0')
d.rectangle((339,92,391,94),fill=bright)
d.rectangle((339,121,391,124),fill=bright)
for x in (339,353,367,380,389):
 d.rectangle((x,93,x+2,123),fill=stone)
# layered roof pyramid
d.polygon([(331,92),(365,67),(400,92)],fill='#0b2633')
d.polygon([(331,92),(365,67),(363,92)],fill=stone)
d.line((333,90,365,69),fill=bright,width=2)
d.line((330,93,399,93),fill=light,width=2)
d.rectangle((364,55,367,69),fill=golddeep);d.rectangle((361,57,370,59),fill=gold)
# distant right arch ruins
d.rectangle((447,183,457,243),fill=shadow);d.rectangle((477,183,489,244),fill=shadow)
d.arc((443,161,492,197),180,360,fill=light,width=8)
d.rectangle((444,200,460,203),fill=stone)
d.rectangle((474,200,489,203),fill=stone)
# sloping foreground seabed steps
d.polygon([(0,292),(152,271),(219,278),(287,258),(386,260),(480,248),(480,320),(0,320)],fill='#102b32')
d.polygon([(0,303),(154,280),(220,286),(287,269),(389,269),(480,259),(480,320),(0,320)],fill='#081c27')
d.polygon([(226,303),(286,276),(313,276),(376,320),(212,320)],fill='#264850')
for yy in range(281,319,5):
 d.line((291-(yy-277)*2,yy,306+(yy-277)*1.25,yy+1),fill='#152f3a',width=2)
# coral stalks and curled kelp (discrete pixel strokes)
for x,y,h in [(252,291,25),(281,286,16),(420,287,38),(457,271,35),(473,289,48),(401,297,30),(208,299,15)]:
 for j in range(3):
  xx=x+(j-1)*4
  for k in range(h):
   z=xx+int(sin(k/5+j)*3)
   d.rectangle((z,y-k,z+1,y-k+1),fill=['#195159','#256262','#38726c'][j])
# foreground columns
for x,y in [(471,209),(203,249)]:
 d.rectangle((x,y,x+9,304),fill='#132c36')
 d.rectangle((x,y,x+2,304),fill='#2d4b4f')
 d.rectangle((x-4,y-4,x+12,y),fill='#24434b')
# mini traveler on path near lower-center
d.ellipse((289,287,316,292),fill='#06151e')
# hood top, face obscured; cloak with angular hem
d.polygon([(300,262),(304,261),(309,265),(310,273),(307,275),(311,286),(302,286),(294,283),(297,273),(296,267)],fill='#0a1f2a')
d.polygon([(297,269),(299,264),(303,263),(302,275),(297,282),(298,286),(294,283)],fill='#367475')
d.rectangle((303,268,307,271),fill='#cfbc92')
d.rectangle((301,285,304,289),fill='#507167');d.rectangle((306,285,309,289),fill='#39585b')
# lantern hanging on right arm
d.line((308,275,315,278),fill='#537c73',width=2)
for k in range(3):
 d.rectangle((313-k,278-k,318+k,284+k),fill=['#6f6246','#a38051','#3b4942'][k],outline=None)
d.rectangle((313,278,318,284),fill='#f5c478');d.rectangle((314,279,317,283),fill='#ffedbc')
d.line((312,277,318,277),fill='#302e27')
# sparse drifting particulate and tiny glints
for j in range(260):
 x=R.randint(214,479);y=R.randint(16,288)
 col=R.choice(['#1f4950','#294d51','#496b63','#1d3b44'])
 if R.random()<.045:col='#8f9270'
 d.point((x,y),fill=col)
# readability vignette left side: subtle blue shade across title area
for x in range(0,480):
 f=0.83*max(0,1-(x/280))**1.2
 if f<=0:continue
 for y in range(0,H):
  old=im.getpixel((x,y));im.putpixel((x,y),tuple(int(a*(1-f)+z*f) for a,z in zip(old,(6,17,28))))
im.save(Path(__file__).parent/'title_scene.png')
