"""Original, deterministic pixel art for Lanternbound. Requires Pillow.
All authored as small collision-independent sprites and 12px terrain cells.
"""
from pathlib import Path
import random, math
from PIL import Image, ImageDraw, ImageColor
HERE=Path(__file__).resolve().parent
PALETTES={
 "cave":   ["#285054","#316066","#21434a","#122b39","#26444d","#407078","#5da59a","#154b63","#236b7e","#3f8690","#dd9b62","#f3d58c"],
 "reef":   ["#2f615d","#3b736a","#25524e","#183b49","#26545a","#48867e","#7eb4a0","#246b79","#318e91","#7bb6a9","#de8175","#ffd095"],
 "ruins":  ["#3c4e55","#4b5e63","#2e404b","#1b2d3b","#3a4851","#6b7e80","#91aaa5","#205363","#38757c","#65908b","#d8ad74","#f3d7ac"],
 "vault":  ["#453d51","#56495e","#383247","#1e263d","#3e4058","#68617b","#a397b6","#273e63","#435b80","#7496ac","#ddac70","#ffe0a0"],
 "abyss":  ["#263e60","#334a6d","#1d3451","#111c35","#223954","#46577d","#7986b0","#1c416a","#31558c","#5b8bb0","#d992ad","#e8c6d6"],
 "temple": ["#365a50","#476a5a","#25473f","#183337","#2c514d","#698677","#a3bc95","#235b64","#397e7c","#80b3a0","#e3b55d","#ffdda1"]
}
def hexcol(x): return ImageColor.getrgb(x)
def mix(a,b,t): return tuple(round(x*(1-t)+y*t) for x,y in zip(hexcol(a) if isinstance(a,str) else a,hexcol(b) if isinstance(b,str) else b))
def bright(c,f):
    r,g,b=hexcol(c) if isinstance(c,str) else c
    return tuple(min(255,max(0,round(v*f))) for v in (r,g,b))
def pix(im, xy, fill): im.putpixel(xy,(*hexcol(fill),255) if isinstance(fill,str) else (*fill,255))
def tile(p, kind, variant, biome="cave"):
    r=random.Random(757+variant*349+kind*251)
    base, light, dark, wall, mid, top, edge, water, wave, shine, accent, gold=p
    im=Image.new("RGBA",(12,12),base)
    d=ImageDraw.Draw(im)
    if kind==0:
        # Broad-scale fractured sandstone/moss floor, with edge-aligned seams.
        c=mix(base,light,0.25+(variant%3)*.15)
        d.rectangle((0,0,11,11),fill=base)
        if variant%3==0: d.rectangle((0,0,11,1),fill=mix(dark,base,.5)); d.line((0,1,11,1),fill=mix(base,light,.5))
        if variant%4==0: d.line((0,0,0,11),fill=dark)
        for _ in range(10):
            x,y=r.randrange(1,12),r.randrange(1,12)
            d.point((x,y), fill=r.choice([dark,c,base,c]))
        if variant in [1,6]:
            d.line([(4,4),(5,5),(5,7),(7,7)],fill=mix(dark,base,.48))
        if variant==7:
            d.line((7,2,8,2),fill=mix(light,base,.35));d.point((8,3),fill=light);d.point((10,10),fill=light)
        # Subtle biome-specific substrate not merely a recolor.
        if biome=="cave" and variant in [2,5,6]:
            d.line([(1,3),(3,3),(5,5),(5,8),(8,9)],fill=mix(dark,base,.22))
            d.point((4,4),fill=mix(light,base,.3))
        elif biome=="reef" and variant in [1,4,6]:
            d.line([(3,5),(2,7),(4,8),(6,7),(7,5)],fill=mix(edge,base,.52))
            d.point((4,7),fill=mix(accent,base,.63))
            d.point((5,6),fill=mix(edge,base,.45))
        elif biome=="ruins":
            if variant%2==0:
                d.line((1,1,10,1),fill=dark);d.line((1,1,1,10),fill=dark)
                d.line((2,2,9,2),fill=mix(light,base,.45))
            if variant in [3,7]:
                d.line((6,5,8,7),fill=mix(dark,base,.2))
                d.point((8,8),fill=mix(dark,base,.2))
        elif biome=="vault":
            if variant%2==0:
                d.rectangle((1,1,10,10),outline=mix(dark,base,.45))
                d.point((2,2),fill=mix(edge,base,.45));d.point((9,9),fill=mix(edge,base,.45))
            if variant in [2,5]:
                d.line([(3,4),(5,4),(5,8),(9,8)],fill=mix(accent,base,.69))
                d.point((9,8),fill=mix(accent,base,.45))
        elif biome=="abyss" and variant in [1,3,4,7]:
            d.line([(0,8),(4,8),(8,4),(11,4)],fill=mix(water,base,.53))
            d.line([(5,9),(8,6),(11,6)],fill=mix(light,base,.56))
        elif biome=="temple" and variant%2==0:
            d.rectangle((1,1,10,10),outline=mix(dark,base,.45))
            d.rectangle((4,4,7,7),outline=mix(edge,base,.74))
            d.point((5,5),fill=mix(accent,base,.62))
    elif kind==1:
        # Stone blocks seen from above. Edges are enhanced by GameArt adjacent to walkable tiles.
        d.rectangle((0,0,11,11),fill=wall)
        if variant%2==0:
            d.rectangle((1,1,10,4),fill=mid);d.line((1,1,10,1),fill=mix(top,mid,.35))
            d.rectangle((0,6,4,10),fill=mid); d.rectangle((6,6,10,10),fill=mix(mid,top,.09))
            d.line((0,6,4,6),fill=mix(mid,top,.4));d.line((6,6,10,6),fill=mix(mid,top,.4))
        else:
            d.rectangle((1,1,4,5),fill=mix(mid,top,.12));d.rectangle((6,1,10,5),fill=mid)
            d.rectangle((1,7,10,10),fill=mid);d.line((1,7,10,7),fill=mix(mid,top,.43))
        for _ in range(9):
            x,y=r.randrange(1,11),r.randrange(1,11); d.point((x,y),fill=r.choice([mid,wall,mix(mid,top,.28)]))
        if variant%4==2: d.line([(5,2),(5,4),(7,5)],fill=wall)
        if variant in [4,7]:
            d.point((2,1),fill=edge);d.point((3,1),fill=mix(edge,mid,.4));d.point((2,2),fill=top)
        # Distinct material blocking and silhouette for each stone family.
        if biome=="cave":
            d.rectangle((1,1,10,10),fill=wall)
            d.polygon([(1,2),(5,1),(8,3),(10,6),(7,10),(2,9),(1,6)],fill=mid)
            d.polygon([(2,3),(5,2),(7,4),(5,7),(2,6)],fill=mix(mid,top,.44))
            d.line([(5,2),(7,3),(8,5)],fill=top)
            d.line([(7,6),(5,7),(5,9)],fill=wall)
            d.point((3,3),fill=edge if variant in [4,7] else top)
        elif biome=="reef":
            d.rectangle((1,1,10,10),fill=wall)
            d.polygon([(2,2),(9,2),(10,4),(9,8),(7,10),(2,9),(1,6)],fill=mid)
            for x,y in [(4,4),(7,3),(7,7),(3,8)]:
                d.rectangle((x-1,y-1,x+1,y+1),fill=mix(mid,top,.56))
                d.point((x,y),fill=wall)
            d.point((2,3),fill=mix(edge,top,.4))
            if variant%3==0: d.line([(8,8),(9,6),(10,6)],fill=mix(accent,top,.28))
        elif biome=="ruins":
            d.line((1,2,10,2),fill=mix(mid,edge,.42))
            if variant%4==0:
                d.rectangle((3,1,8,10),fill=mix(mid,top,.18))
                d.line((3,2,3,9),fill=top);d.line((8,2,8,9),fill=wall)
                d.line((5,2,5,9),fill=mix(mid,top,.34));d.line((2,1,9,1),fill=edge)
        elif biome=="vault":
            d.rectangle((1,1,10,10),fill=mid);d.rectangle((2,2,9,9),outline=wall)
            d.line((2,2,9,2),fill=top);d.line((2,2,2,9),fill=top)
            for xx,yy in [(3,3),(8,3),(3,8),(8,8)]: d.point((xx,yy),fill=mix(accent,top,.4))
            if variant%2==0:
                d.rectangle((4,4,7,7),fill=wall);d.line((4,5,7,5),fill=top);d.line((4,7,7,7),fill=top)
        elif biome=="abyss":
            d.polygon([(1,2),(7,1),(11,4),(8,10),(2,9)],fill=mid)
            d.polygon([(2,3),(7,2),(6,7),(3,8)],fill=mix(mid,top,.4))
            d.line([(7,2),(6,5),(8,7),(7,10)],fill=wall)
            if variant in [1,5,7]:
                d.line([(7,3),(6,5),(7,6)],fill=mix(accent,edge,.3))
                d.point((6,5),fill=edge)
        elif biome=="temple":
            d.rectangle((1,1,10,10),fill=mid)
            d.rectangle((2,2,9,9),outline=top);d.line((2,2,9,2),fill=edge)
            if variant%2==0:
                d.rectangle((4,4,7,7),outline=mix(accent,top,.55))
                d.point((5,5),fill=accent)
            else:
                d.line((3,6,8,6),fill=mix(accent,top,.55));d.point((5,6),fill=gold)
    elif kind==2:
        d.rectangle((0,0,11,11),fill=water)
        for y in [1,6,10]:
            x=(r.randrange(0,8)+variant)%9
            d.line((x,y,min(11,x+r.randrange(2,5)),y),fill=mix(water,wave,.65))
            if (y+variant)%3==0: d.point((x,y),fill=mix(wave,shine,.5))
        d.point((r.randrange(11),r.randrange(12)),fill=base)
    elif kind==3:
        im=tile(p,0,variant,biome); d=ImageDraw.Draw(im)
        # Hazard telegraphed with red-gold warning thorns atop a distinct low dark bed.
        d.rectangle((1,2,10,10),fill=mix(wall,accent,.13))
        d.line((2,10,9,10), fill=mix(accent,wall,.45))
        for x,y,h in [(2,8,4),(6,9,6),(9,7,4)]:
            d.polygon([(x-1,y),(x,y-h),(x+2,y),(x+1,y+1)],fill=mix(accent,dark,.24))
            d.line((x,y-h+1,x,y), fill=accent);d.point((x,y-h),fill=gold)
    else:
        im=tile(p,0,variant,biome); d=ImageDraw.Draw(im)
        # Decorative but safely walkable. Ancient channel markers and bioluminescent mosaics.
        if variant%3==0:
            d.rectangle((2,2,9,9),outline=dark);d.rectangle((4,4,7,7),outline=mix(edge,base,.25))
            d.point((5,5),fill=accent);d.point((6,6),fill=mix(gold,base,.5))
        elif variant%3==1:
            d.line([(1,7),(3,5),(5,6),(7,3),(9,4)],fill=mix(edge,base,.3))
            d.point((3,5),fill=shine);d.point((7,3),fill=shine);d.point((9,4),fill=mix(accent,base,.4))
        else:
            d.line((2,2,9,2),fill=dark);d.line((2,9,9,9),fill=dark)
            d.rectangle((5,3,6,8),fill=mix(edge,base,.47));d.rectangle((3,5,8,6),fill=mix(edge,base,.47));d.point((5,5),fill=accent)
    return im
for biome,p in PALETTES.items():
    atlas=Image.new("RGBA",(96,60))
    for typ in range(5):
        for v in range(8): atlas.paste(tile(p,typ,v,biome),(v*12,typ*12))
    atlas.save(HERE/f"tiles_{biome}.png")
    # Beacon floor medallion. A deliberately flat carved relief; no implied collision.
    im=Image.new("RGBA",(36,36));d=ImageDraw.Draw(im)
    base,light,dark,wall,mid,top,edge,water,wave,shine,accent,gold=p
    def rgba(c,a): return (*hexcol(c),a)
    # restrained inlaid octagonal border, consonant with a tile-size platform
    octagon=[(11,1),(24,1),(34,11),(34,24),(24,34),(11,34),(1,24),(1,11),(11,1)]
    inner=[(12,4),(23,4),(31,12),(31,23),(23,31),(12,31),(4,23),(4,12),(12,4)]
    d.polygon(octagon,fill=rgba(dark,178));d.line(octagon,fill=rgba(edge,224),width=1)
    d.line(inner,fill=rgba(light,220),width=1)
    for j in range(4):
        a0=(j+0.5)*math.pi/2
        qx,qy=18+round(math.cos(a0)*18),18+round(math.sin(a0)*18)
        d.rectangle((qx-1,qy-1,qx+1,qy+1),fill=rgba(accent,205))
    if biome=="cave":
        d.line([(7,19),(12,11),(20,9),(25,14),(27,20),(22,26),(15,27),(11,23),(11,19),(14,15),(20,14),(22,18),(19,21),(16,19)],fill=rgba(edge,220),width=2)
        d.point((19,20),fill=rgba(gold,255))
    elif biome=="reef":
        # Coral/sea-flower branches, not spiky hazard tiles.
        for a0 in [j*math.tau/6 for j in range(6)]:
            x,y=18+round(math.cos(a0)*10),18+round(math.sin(a0)*10)
            x2,y2=18+round(math.cos(a0)*6),18+round(math.sin(a0)*6)
            d.line([(18,18),(x2,y2),(x,y)],fill=rgba(edge,215),width=2)
            d.ellipse((x-2,y-2,x+2,y+2),outline=rgba(accent,220))
        d.ellipse((15,15,20,20),fill=rgba(gold,225))
    elif biome=="ruins":
        d.polygon([(18,7),(13,11),(13,19),(10,23),(26,23),(23,19),(23,11)],outline=rgba(gold,230))
        d.line((12,24,24,24),fill=rgba(edge,230),width=2)
        d.point((17,25),fill=rgba(accent,240));d.point((18,25),fill=rgba(gold,230))
        for x,y in [(8,9),(26,9),(8,27),(26,27)]:
            d.line((x-1,y,x+1,y),fill=rgba(edge,220));d.point((x,y-1),fill=rgba(accent,230))
    elif biome=="vault":
        for j in range(8):
            a0=j*math.tau/8
            qx,qy=18+round(math.cos(a0)*10),18+round(math.sin(a0)*10)
            d.rectangle((qx-2,qy-2,qx+2,qy+2),fill=rgba(accent,220))
        d.ellipse((9,9,26,26),outline=rgba(gold,235),width=2)
        d.ellipse((14,14,21,21),outline=rgba(edge,220),width=2)
        d.line((18,6,18,9),fill=rgba(gold,215));d.line((18,26,18,29),fill=rgba(gold,215))
    elif biome=="abyss":
        d.line([(7,22),(12,16),(16,15),(20,19),(24,19),(29,13)],fill=rgba(shine,230),width=2)
        d.line([(7,25),(12,19),(16,18),(20,22),(24,22),(29,16)],fill=rgba(edge,210),width=1)
        for x,y in [(12,9),(25,26),(23,8),(8,27)]: d.point((x,y),fill=rgba(accent,225))
        d.ellipse((16,6,19,9),fill=rgba(gold,215))
    else:
        # Eight-direction lighthouse compass rose.
        d.polygon([(18,6),(20,15),(27,9),(22,16),(30,18),(22,20),(27,27),(20,22),(18,30),(16,22),(9,27),(14,20),(6,18),(14,16),(9,9),(16,15)],fill=rgba(gold,220))
        d.polygon([(18,12),(24,18),(18,24),(12,18)],outline=rgba(edge,240))
        d.rectangle((17,17,19,19),fill=rgba(dark,230))
    im.save(HERE/f"landmark_{biome}.png")
    # Very restrained broad-scale light as an alpha overlay. Native map texture
    # size, baked once by GameArt in a single image blend. Terrain remains clear.
    ambient=Image.new("RGBA",(384,240))
    pixels=[]
    shade=hexcol(wall)
    cool=hexcol(shine if biome in ("reef","abyss","cave") else top)
    warm=hexcol(accent)
    random_phase=list(PALETTES).index(biome)*.71
    for yy in range(240):
        y=(yy-119.5)/120
        for xx in range(384):
            x=(xx-191.5)/192
            edge_f=max(0,(math.sqrt(x*x+y*y)-.40)/1.05)
            # Soft under-sea caustic bands; upper-center remains navigable.
            band1=math.exp(-((x + .42*y -.18*math.sin(random_phase))/.28)**2)
            band2=math.exp(-((x - .56*y -.51)/.32)**2)
            broad=max(band1*.70,band2*.50)*(1-edge_f*.55)
            light_a=round(max(0,broad)*15)
            shade_a=round(8+edge_f*26)
            # RGB mixed before final alpha to permit one fast native blend.
            if biome in ["vault","temple"]:
                glow_col=mix(cool,warm,.33)
            else:
                glow_col=cool
            alpha=min(44,shade_a+light_a)
            col=mix(shade,glow_col,light_a/max(1,shade_a+light_a))
            pixels.append((*col,alpha))
    ambient.putdata(pixels)
    ambient.save(HERE/f"ambient_{biome}.png")
# Sprites. Native grid, 2px world scaling; manually drawn pixel clusters, not traced.
DARK="#10202e"; DARK2="#1b3140"; MID="#315a60"; TEAL="#408b86"; TEAL_LT="#78c5ab"; IVORY="#f9e9b5"; HAIR="#452e32"; GOLD="#eda85e"; GOLD_LT="#ffd991"
def player_sprite(direction,pose):
    """Keeper's hand-authored 4-frame contact/pass gait + readable action poses.
    Every image uses the same 18x20 grid and fixed ground anchor (9,16).
    Internal anatomy/cloth/feet move; the world collision position does not.
    Side sprites face right and are mirrored by the renderer.
    """
    im=Image.new("RGBA",(18,20));d=ImageDraw.Draw(im)
    walking=isinstance(pose,int)
    step=pose%4 if walking else 0
    passing=walking and step in (1,3)
    contact=walking and step in (0,2)
    cast=pose=="cast"; dash=pose=="dash"
    # Contact creates a planted stance; passing lifts/compresses the hood 1px.
    hx=1 if dash and direction=="side" else 0
    hy=-1 if (passing or (dash and direction=="back")) else (1 if dash and direction=="front" else 0)
    # Cape hem shifts with the stride. Retain the original angular teal silhouette.
    sway=(-1 if step in (0,1) else 1) if walking else 0
    if dash and direction=="side":
        # Cape trails to the left; lean into the committed dash direction.
        d.polygon([(6,7),(13,8),(15,11),(14,16),(9,17),(4,17),(1,15),(0,12),(4,11)],fill=DARK)
        d.polygon([(6,8),(12,9),(13,12),(12,15),(8,16),(4,15),(2,13),(5,12)],fill=MID)
        d.polygon([(6,9),(9,9),(8,14),(4,15),(3,13),(6,12)],fill=TEAL)
        d.line([(2,14),(6,13),(9,10)],fill=TEAL_LT)
        d.line([(10,11),(10,14),(12,15)],fill="#28474c")
    elif dash:
        # Cape flares rearward in front/back dash; avoid changing body centering.
        d.polygon([(5,7),(12,7),(15,10),(17,15),(14,17),(9,16),(4,17),(0,15),(2,10)],fill=DARK)
        d.polygon([(5,8),(12,8),(14,11),(15,15),(12,16),(9,15),(5,16),(2,14),(4,10)],fill=MID)
        d.polygon([(5,9),(8,9),(8,14),(5,15),(2,14),(4,11)],fill=TEAL)
        d.line([(4,11),(3,14),(6,15)],fill=TEAL_LT)
        d.line([(10,10),(13,12),(13,15)],fill="#28474c")
    elif cast:
        d.polygon([(5,7),(12,7),(14,9),(15,15),(13,18),(4,18),(2,15),(3,10)],fill=DARK)
        d.polygon([(5,8),(12,8),(13,11),(13,16),(11,17),(5,17),(4,15),(4,11)],fill=MID)
        d.polygon([(5,9),(8,9),(8,16),(5,16),(4,15),(4,12)],fill=TEAL)
        # Free arm outstretched; a grounded bracing pose rather than a bob.
        d.line([(4,10),(2,11),(1,13)],fill=DARK,width=2)
        d.line([(4,10),(2,11),(2,12)],fill=TEAL_LT)
        d.point((1,13),fill="#96785e")
        d.line([(10,10),(11,13),(10,16),(12,17)],fill="#28474c")
    else:
        d.polygon([(5,7),(12,7),(14,10),(15+sway,15),(13+sway,17),(4+sway,17),(2+sway,15),(3,11)],fill=DARK)
        d.polygon([(5,8),(12,8),(13,12),(13+sway,15),(11+sway,16),(5+sway,16),(4+sway,14),(4,11)],fill=MID)
        d.polygon([(5,9),(8,9),(8+sway,15),(5+sway,15),(4+sway,14),(4,12)],fill=TEAL)
        d.line([(10,10),(11,12),(10+sway,14),(12+sway,16)],fill="#28474c")
        if walking:
            # Off-hand swings opposite its boot, a 1px silhouette movement.
            arm_y=10+(1 if step in (0,3) else 0)
            d.line([(4,10),(3,arm_y+2),(3,arm_y+4)],fill=DARK,width=2)
            d.line([(4,11),(3,arm_y+2)],fill=TEAL_LT)
            d.point((3,arm_y+4),fill="#8c735b")
    # Four true walking frames; opposite contact and both crossing/passing
    # frames are individually posed. Boot soles keep the common baseline.
    if cast:
        feet=[(3,17,6,19),(11,17,14,19)]
    elif dash:
        feet=[(3,16,6,18),(8,17,11,19)] if direction=="side" else [(5,17,7,19),(10,16,13,18)]
    elif not walking:
        feet=[(5,17,7,19),(10,17,12,19)]
    elif direction=="side":
        feet=[
            [(3,17,6,18),(12,17,15,19)],      # left contact
            [(7,16,10,18),(10,17,12,19)],     # passing
            [(12,17,14,18),(3,17,6,19)],      # opposite contact
            [(9,16,12,18),(6,17,9,19)],       # opposite passing
        ][step]
    else:
        feet=[
            [(10,16,12,17),(4,17,7,19)],
            [(5,16,7,17),(8,17,10,19)],
            [(5,16,7,17),(10,17,13,19)],
            [(10,16,12,17),(7,17,9,19)],
        ][step]
    # Far boot dark; near boot heel and wet leather highlight. Receding boot
    # may be partially tucked beneath cape, as in the original sprite.
    for j,(x0,y0,x1,y1) in enumerate(feet):
        d.rectangle((x0,y0,x1,y1),fill=DARK if j==0 else "#263a43")
        d.line((x0,y0,x1,y0),fill="#435960" if j==0 else "#637276")
        d.line((x0,y1,x1,y1),fill="#182a34")
    # Original diving hood stitched/faceted silhouette, with pose-local offset.
    def hp(points): return [(x+hx,y+hy) for x,y in points]
    d.polygon(hp([(5,1),(11,1),(14,4),(14,8),(12,10),(5,10),(3,8),(3,4)]),fill=DARK)
    d.polygon(hp([(6,2),(11,2),(13,4),(13,7),(11,9),(5,9),(4,7),(4,4)]),fill=TEAL)
    d.line(hp([(5,4),(6,3),(11,3)]),fill=TEAL_LT); d.point((5+hx,5+hy),fill=TEAL_LT)
    d.line(hp([(12,5),(12,7)]),fill=MID)
    if direction=="back":
        d.line(hp([(8,4),(8,8)]),fill=MID);d.point((8+hx,3+hy),fill=TEAL_LT)
        d.rectangle((6,10,10,11),fill="#ad8f69");d.rectangle((7,11,9,15),fill="#3b4a43")
        d.point((8,12),fill=GOLD)
    elif direction=="side":
        d.polygon(hp([(8,5),(12,4),(13,6),(12,8),(9,8),(8,7)]),fill="#1f3940")
        d.rectangle((10+hx,5+hy,11+hx,6+hy),fill=GOLD_LT);d.point((12+hx,7+hy),fill="#906a54")
        d.line(hp([(6,5),(6,7)]),fill=MID)
    else:
        d.polygon(hp([(5,5),(11,5),(12,6),(11,8),(6,8),(5,7)]),fill="#213845")
        d.point((6+hx,6+hy),fill=GOLD_LT);d.point((10+hx,6+hy),fill=GOLD_LT);d.line(hp([(7,8),(9,8)]),fill="#8b7055")
        d.rectangle((7,10,9,11),fill="#a57a48");d.point((8,10),fill=GOLD_LT)
    # Copper lantern animates with the hand: passing/contact sway, raised
    # luminous cast pose, tucked dash. Back idle retains original pack light;
    # back cast/dash exposes the carried lantern over the shoulder.
    if direction!="back" or cast or dash:
        lx=14 if direction in ("side","back") else 13
        ly=12
        if walking:
            ly += (0,1,0,-1)[step]
            lx -= 1 if step==3 else 0
        if cast:
            ly=5 if direction=="back" else (7 if direction=="side" else 6)
            # Raised arm joins the lantern, silhouette remains continuous.
            d.line([(12,10),(14,9),(lx+1,ly+2)],fill=DARK,width=2)
            d.line([(12,10),(14,9),(lx+1,ly+2)],fill=TEAL_LT)
        elif dash:
            ly=9 if direction=="side" else (7 if direction=="back" else 10)
            d.line([(12,10),(lx+1,ly+1)],fill=DARK,width=2)
        else:
            d.line([(12,11),(lx,ly+1)],fill="#634f43",width=2)
        d.rectangle((lx,ly,lx+3,ly+3),fill=DARK)
        d.rectangle((lx+1,ly+1,lx+2,ly+2),fill=GOLD_LT)
        d.point((lx+1,ly+1),fill=IVORY)
        d.line((lx,ly,lx+3,ly),fill=GOLD)
        d.line((lx,ly+3,lx+3,ly+3),fill="#a66b50")
        if cast:
            # Inner flame is brighter; no oversized fake projectile in sprite.
            d.point((lx+2,ly+1),fill=IVORY)
    return im
for direction in ["front","back","side"]:
    for pose in [0,1,2,3,"idle","cast","dash"]:
        player_sprite(direction,pose).save(HERE/f"hero_{direction}_{pose}.png")
def lurker(step):
    im=Image.new("RGBA",(18,14));d=ImageDraw.Draw(im)
    shell="#7b4658"; shine="#d17c78"; core="#a85766"
    # Scuttling shell crab: angular pink shell and visibly pointed pincers
    d.line([(4,8),(1,10),(0,12)],fill=DARK,width=2);d.line([(5,10),(4,12),(2,13)],fill="#643948",width=2)
    d.line([(13,8),(16,10),(17,12)],fill=DARK,width=2);d.line([(12,10),(14,12),(15,13)],fill="#643948",width=2)
    d.polygon([(4,3),(7,1),(11,1),(14,3),(15,8),(12,11),(5,11),(2,8)],fill=DARK)
    d.polygon([(5,3),(7,2),(11,2),(13,4),(13,8),(11,9),(6,9),(4,7)],fill=core)
    d.line([(5,4),(7,3),(10,3),(12,4)],fill=shine); d.line((5,8,12,8),fill=shell)
    d.line((8,3,8,5),fill=shell);d.line((10,4,10,6),fill="#d38b83")
    d.point((6,6),fill=GOLD_LT);d.point((11,6),fill=GOLD_LT)
    d.polygon([(2,5-step),(0,3-step),(1,7-step),(0,8-step),(3,9-step),(5,7-step)],fill=DARK)
    d.polygon([(2,5-step),(1,6-step),(2,8-step),(4,7-step)],fill=shine)
    d.polygon([(15,5+step),(17,3+step),(16,7+step),(17,9+step),(14,10+step),(12,7+step)],fill=DARK)
    d.polygon([(15,6+step),(16,7+step),(15,9+step),(13,7+step)],fill=shine)
    return im
def wisp(step):
    im=Image.new("RGBA",(16,20));d=ImageDraw.Draw(im)
    a="#656899";b="#b6a1d5";c="#83cbde"
    for x,y in [(4,12),(7,13),(10,12),(12,11)]:
        d.line([(x,y),(x+(step*2-1),y+3),(x,y+5)],fill=a,width=1)
        d.point((x,y+5),fill=c)
    d.polygon([(4,2),(11,2),(14,5),(15,10),(13,12),(3,12),(0,9),(1,5)],fill=DARK)
    d.polygon([(5,3),(10,3),(13,5),(14,9),(12,11),(3,11),(2,8),(3,5)],fill=a)
    d.line([(4,5),(5,4),(10,4),(12,6)],fill=b,width=2)
    d.rectangle((5,7,10,10),fill="#586285"); d.point((5,8),fill=c);d.point((10,8),fill=c)
    d.line((4,11,11,11),fill=c); d.point((6,5),fill="#e4b8ea");d.point((11,6),fill="#d7b2de")
    return im
def sentinel(step):
    im=Image.new("RGBA",(20,24));d=ImageDraw.Draw(im)
    iron="#48576d"; high="#91a5a4"; rust="#8a685a"; eye="#f2a66d"
    d.rectangle((5+step,19,8+step,22),fill=DARK);d.rectangle((11-step,19,14-step,23),fill=DARK)
    d.rectangle((6+step,20,8+step,21),fill=iron);d.rectangle((11-step,20,13-step,22),fill=iron)
    d.polygon([(5,8),(14,8),(17,11),(17,19),(13,20),(6,20),(3,17),(3,11)],fill=DARK)
    d.rectangle((5,10,14,17),fill=iron);d.rectangle((6,11,13,11),fill=high)
    d.rectangle((8,13,11,16),fill=rust); d.point((9,14),fill=eye)
    d.rectangle((2,10,5,17),fill="#30404f");d.line((2,10,2,15),fill=high)
    d.rectangle((14,10,17,17),fill="#344451");d.line((17,10,17,15),fill=rust)
    d.polygon([(6,1),(13,1),(15,4),(15,8),(13,10),(6,10),(4,7),(4,4)],fill=DARK)
    d.polygon([(7,2),(12,2),(14,4),(14,7),(12,9),(7,9),(5,7),(5,4)],fill=iron)
    d.line([(6,4),(7,3),(12,3)],fill=high);d.rectangle((7,5,12,7),fill="#283c4c")
    d.line((8,6,11,6),fill=eye)
    d.rectangle((0,15,3,19),fill=DARK);d.line((1,16,1,18),fill=rust)
    d.rectangle((16,15,19,19),fill=DARK);d.line((18,16,18,18),fill=rust)
    return im
def warden(step):
    im=Image.new("RGBA",(36,38)); d=ImageDraw.Draw(im)
    shell="#324f68"; dark="#1c2e48"; jade="#588b9a"; hot="#e5a86b"; eye="#fff0a5"
    # Ancient leviathan-armor silhouette, fins, twin orbital lanterns and ornate crest.
    d.polygon([(12,8),(8,2),(6,0),(5,12),(1,10),(0,22),(7,28),(11,35),(24,36),(30,29),(35,24),(35,10),(30,12),(29,1),(26,0),(23,8)],fill=DARK)
    d.polygon([(11,10),(8,4),(7,12),(3,12),(2,21),(6,25),(11,29)],fill=dark)
    d.polygon([(25,10),(28,4),(29,12),(33,12),(33,22),(29,26),(24,30)],fill=dark)
    d.line([(7,5),(8,12),(5,14),(4,19)],fill=jade,width=2);d.line([(28,5),(27,12),(30,14),(31,19)],fill=jade,width=2)
    d.polygon([(11,9),(15,6),(20,6),(25,9),(28,14),(28,24),(24,30),(11,30),(7,24),(7,14)],fill=DARK)
    d.polygon([(12,10),(15,8),(20,8),(24,10),(26,15),(26,23),(23,27),(12,27),(9,23),(9,15)],fill=shell)
    d.polygon([(12,12),(17,10),(22,12),(24,16),(22,21),(17,23),(12,21),(10,16)],fill="#41667c")
    d.line([(11,14),(14,11),(19,10),(23,12)],fill=jade,width=2)
    d.polygon([(12,15),(16,13),(20,13),(23,16),(21,19),(14,19)],fill=dark)
    d.rectangle((16,14,19,17),fill=hot); d.rectangle((17,14,18,16),fill=eye)
    d.line((12,24,22,24),fill=jade); d.line((15,21,15,24),fill=hot);d.line((20,21,20,24),fill=hot)
    d.polygon([(13,27),(15,26),(17,30),(19,30),(21,26),(23,27),(22,33),(18,35),(13,33)],fill=dark)
    d.line((16,31,19,31),fill=hot);d.point((17,32),fill=eye)
    # Arms double as armored claws; glowing rivets.
    for x,y in [(3,21-step),(29,21+step)]:
        d.polygon([(x,y),(x+4,y-2),(x+6,y),(x+6,y+7),(x+3,y+9),(x,y+6)],fill=DARK)
        d.line((x+1,y+1,x+4,y),fill=jade,width=2)
        d.rectangle((x+2,y+3,x+4,y+5),fill=hot);d.point((x+3,y+3),fill=eye)
    d.line((15,4,19,4),fill=hot); d.point((17,2),fill=eye);d.point((17,3),fill=hot)
    return im
for name,fn in [("lurker",lurker),("wisp",wisp),("sentinel",sentinel),("warden",warden)]:
    for step in range(2): fn(step).save(HERE/f"{name}_{step}.png")
# Compact world items with colored silhouettes and crisp white accents.
for kind in ("shard","heart","spark"):
    im=Image.new("RGBA",(10,12));d=ImageDraw.Draw(im)
    if kind=="shard":
        d.polygon([(5,0),(9,4),(9,7),(5,11),(1,7),(1,4)],fill=DARK)
        d.polygon([(5,1),(8,4),(8,7),(5,9),(2,6),(2,4)],fill="#e5a267")
        d.polygon([(5,1),(5,8),(2,6),(2,4)],fill="#ffde8a")
        d.point((5,2),fill=IVORY)
    elif kind=="heart":
        d.polygon([(0,2),(2,0),(4,0),(5,2),(6,0),(8,0),(9,2),(9,6),(5,11),(0,6)],fill=DARK)
        d.polygon([(1,2),(2,1),(4,1),(5,3),(6,1),(8,1),(8,5),(5,9),(1,5)],fill="#de807a")
        d.line((2,2,3,2),fill="#ffbdad")
    else:
        d.polygon([(4,0),(7,3),(7,5),(9,6),(5,11),(1,7),(2,5),(2,3)],fill=DARK)
        d.polygon([(4,1),(6,3),(6,5),(8,6),(5,9),(2,7),(3,5),(3,3)],fill="#6ecfc9")
        d.line((4,3,4,6),fill="#c3eee0");d.point((5,7),fill="#a5f0e4")
    im.save(HERE/f"item_{kind}.png")
for state in ("off","on"):
    im=Image.new("RGBA",(16,24));d=ImageDraw.Draw(im)
    d.polygon([(2,19),(6,17),(10,17),(14,19),(15,22),(0,22)],fill=DARK)
    d.polygon([(3,19),(7,18),(10,18),(13,20),(13,21),(2,21)],fill="#495f69")
    d.line((3,20,12,20),fill="#71868a")
    d.rectangle((6,10,9,18),fill=DARK);d.rectangle((7,11,8,18),fill="#829391")
    d.polygon([(3,5),(7,2),(9,2),(13,5),(13,11),(9,14),(6,14),(3,11)],fill=DARK)
    d.polygon([(4,6),(7,3),(9,3),(12,6),(12,10),(9,12),(6,12),(4,10)],fill="#987150" if state=="off" else "#df9959")
    if state=="on":
        d.polygon([(7,5),(9,5),(10,7),(10,9),(8,11),(6,9),(6,7)],fill="#ffcf80")
        d.line((8,6,8,9),fill="#fff1b2")
    else:
        d.rectangle((6,6,10,10),fill="#34434b");d.point((8,8),fill="#886a52")
    d.line((5,6,5,10),fill="#b39b74");d.line((11,6,11,10),fill="#79654b")
    d.point((8,2),fill="#d8b981")
    im.save(HERE/f"beacon_{state}.png")
for state in ("locked","open"):
    im=Image.new("RGBA",(22,22));d=ImageDraw.Draw(im)
    d.polygon([(1,7),(6,1),(15,1),(20,7),(20,21),(17,21),(17,8),(14,5),(7,5),(4,8),(4,21),(1,21)],fill=DARK)
    d.polygon([(2,7),(6,2),(15,2),(19,7),(19,20),(18,20),(18,8),(14,4),(7,4),(3,8),(3,20),(2,20)],fill="#65787d")
    d.line([(3,7),(7,3),(14,3),(18,7)],fill="#98a89e")
    d.rectangle((5,8,16,21),fill="#263c4d" if state=="locked" else "#35656a")
    d.rectangle((6,9,15,20),outline="#6a7d7c" if state=="locked" else "#8cceae")
    if state=="locked":
        d.rectangle((9,11,12,13),outline="#e2a167")
        d.rectangle((8,14,13,17),fill="#b78e5e");d.point((10,15),fill="#35424a")
        d.line((5,20,16,20),fill="#3b5260")
    else:
        d.polygon([(11,6),(13,10),(11,15),(8,10)],fill="#e4e4a1")
        d.line((11,7,11,12),fill="#fff0ba")
        d.line((7,17,14,17),fill="#94d7bd");d.line((6,20,15,20),fill="#639d92")
    im.save(HERE/f"exit_{state}.png")
