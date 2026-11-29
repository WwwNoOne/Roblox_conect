from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import sys

from containment import create, local, ZONES, HUE, PADS, BAY, RING_OUT

map_data = create()
img = Image.new("RGB", (1560, 1200), "#101b21")
d = ImageDraw.Draw(img)
fonts = Path("/usr/share/fonts/TTF")
def font(sz, name="DejaVuSans-Bold"):
    return ImageFont.truetype(str(fonts / (name + ".ttf")), sz)

def text(x, y, label, fill="#e8ebe6", sz=20, name="DejaVuSans-Bold", anchor=None):
    d.text((x,y), label, font=font(sz,name), fill=fill, anchor=anchor)

def mix(a,b,f):
    return tuple(round(a[i]*(1-f) + b[i]*f) for i in range(3))

def point(x,z):
    return (550 + x*3.80, 615 + z*3.80)

def rect(bounds, **kwargs):
    x0,x1,z0,z1 = bounds
    d.rectangle((*point(x0,z0),*point(x1,z1)), **kwargs)

def route(points,color,width):
    d.line([point(*p) for p in points],fill=color,width=width,joint="curve")

def disc(x,z,rad,**kwargs):
    a,b=point(x,z)
    d.ellipse((a-rad,b-rad,a+rad,b+rad),**kwargs)

def diamond(x,z,size,color):
    a,b=point(x,z)
    d.polygon([(a,b-size),(a+size,b),(a,b+size),(a-size,b)], fill=color)
    d.ellipse((a-1.8,b-1.8,a+1.8,b+1.8),fill="#172229")

for x in range(49,1510,24):
    d.line((x,136,x,1143),fill="#16252c")
for y in range(141,1143,24):
    d.line((48,y,1506,y),fill="#16252c")
d.rounded_rectangle((40,135,1054,1157),radius=14,outline="#32454c",width=2)
d.rounded_rectangle((1080,136,1519,1157),radius=14,fill="#15232b",outline="#32454c",width=2)
d.rectangle((46,42,51,108),fill="#e9b66e")
text(69,49,"Unidad de Contención",sz=47)
text(72,105,"Nivel 6  /  Planta del encuentro",fill="#a8bbc0",sz=17,name="DejaVuSansMono")
text(1508,55,"ROBLOX  /  LEVEL_6",fill="#8aa6ad",sz=16,name="DejaVuSansMono",anchor="ra")

floor_styles={"Piso_Arena":"#37474b","Piso_N":"#35585b","Piso_S":"#35585b","Piso_E":"#35585b","Piso_O":"#35585b"}
room_code={zone.rect:zone for zone in ZONES}
for name,x0,x1,z0,z1 in map_data.records:
    bounds=(x0,x1,z0,z1)
    color=floor_styles.get(name, "#3a6365")
    if bounds in room_code:
        color=mix((38,49,56),HUE[room_code[bounds].side],.22)
    rect(bounds,fill=color)
rect(BAY,fill="#304a50")

xe,ye=point(0,0)
for r, color in [(33.0,"#617471"),(28.9,"#a28156"),(23.8,"#777771")]:
    r*=3.80
    for angle in range(0,360,45):
        d.arc((xe-r,ye-r,xe+r,ye+r),angle+3,angle+42,fill=color,width=2)
# Service ring wayfinding and the open connections to the arena.
route([(-66,-66),(66,-66),(66,66),(-66,66),(-66,-66)], "#579193", 2)
for (x,z) in [(0,-1),(1,0),(0,1),(-1,0)]:
    route([(x*65,z*65),(x*52,z*52),(x*47,z*47)], "#d0a967", 4)
route([(0,68),(0,101)], "#86c3be", 4)
a,b=point(0,79)
d.polygon([(a,b-10),(a-6,b),(a+6,b)],fill="#a4d1cb")
d.rounded_rectangle((*point(-13.28,99.5),*point(13.28,131.05)),radius=8,fill="#223842",outline="#87c9c3",width=2)
ax,ay=point(0,100.1)
d.line((ax-19,ay,ax+19,ay),fill="#afd9cc",width=5)

walls=("MuroArena_","ParedExterior_","ParedInterior_","MuroPaso_","ParedLateral_","ParedFondo","MuroBahia","MuroPosterior","Masa")
for p in map_data.model.iter():
    if p.cls != "Part" or "size" not in p.props or not p.props.get("collide") or not p.name.startswith(walls):
        continue
    x,y,z=p.props["pos"]
    w,h,l=p.props["size"]
    if y-h/2>.1:
        continue
    rect((x-w/2,x+w/2,z-l/2,z+l/2),fill="#111d24",outline="#788e90",width=1)

for zone in ZONES:
    c=HUE[zone.side]
    for u in zone.doors:
        a=local(zone.side,u-4.25,RING_OUT)
        b=local(zone.side,u+4.25,RING_OUT)
        route([a,b],c,4)
    x,z=zone.socket
    diamond(x,z,9,c)
    x,z=local(zone.side,zone.center,RING_OUT+13.8)
    a,b=point(x,z)
    d.rounded_rectangle((a-19,b-17,a+19,b+17),radius=5, fill="#212f36",outline=mix((41,55,61),c,.70),width=1)
    text(a,b+.2,f"{zone.id:02}",fill=c,sz=18,name="DejaVuSansMono",anchor="mm")

diamond(0,0,13,"#f1b978")
text(xe,ye+28,"ARENA DEL JEFE",fill="#f1d9b4",sz=21,anchor="mt")
text(xe,ye+55,"100 × 100 studs",fill="#bac7c4",sz=15,name="DejaVuSansMono",anchor="mt")
x,y=point(0,115)
text(x,y-6,"ASCENSOR",fill="#b8ded9",sz=15,anchor="mm")
text(x,y+17,"ACOPLE",fill="#8dbab9",sz=12,name="DejaVuSansMono",anchor="mm")
text(74,175,"N",fill="#b7c9c9",sz=18,name="DejaVuSansMono",anchor="mm")
d.polygon([(74,191),(66,207),(74,204),(82,207)],fill="#9ab5b6")
d.line((72,1120,148,1120),fill="#8dacb2",width=2)
for x in (72,110,148):
    d.line((x,1115,x,1125),fill="#8dacb2",width=1)
text(72,1130,"0",fill="#9bb3b6",sz=11,name="DejaVuSansMono",anchor="mt")
text(148,1130,"20 studs",fill="#9bb3b6",sz=11,name="DejaVuSansMono",anchor="mt")

text(1117,181,"Sectores de energía",sz=26)
text(1119,224,"10 puestos de generadores",fill="#a7bec0",sz=17,name="DejaVuSansMono")
for i, zone in enumerate(ZONES):
    y=280+i*57
    if i%2==0:
        d.rounded_rectangle((1108,y-9,1492,y+37),radius=7, fill="#1d2e36")
    text(1128,y+3,f"{zone.id:02}",fill=HUE[zone.side],sz=18,name="DejaVuSansMono")
    text(1180,y,zone.name,fill="#e0e9e6",sz=19)
d.line((1114,854,1488,854),fill="#39515a",width=2)
text(1117,882,"Leyenda",sz=25)
for i,(kind,label) in enumerate([("boss","Aparición del Investigador"),("gen","Puesto de generador"),("gate","Acceso a la arena"),("elevator","Salida de la cabina")]):
    y=943+47*i
    if kind in ("boss","gen"):
        color="#e9b66e" if kind=="boss" else "#91c6bb"
        d.polygon([(1130,y-8),(1138,y),(1130,y+8),(1122,y)],fill=color)
    elif kind=="gate":
        d.line((1121,y,1139,y),fill="#d0a967",width=4)
    else:
        d.polygon([(1130,y-8),(1124,y+2),(1128,y+2),(1128,y+8),(1132,y+8),(1132,y+2),(1136,y+2)],fill="#a4d1cb")
    text(1154,y,label,fill="#bcd3d4",sz=16,name="DejaVuSans",anchor="lm")

dest = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets_build/exports/Level_6_Planta.png"
dest.parent.mkdir(parents=True, exist_ok=True)
img.save(dest, optimize=True)
