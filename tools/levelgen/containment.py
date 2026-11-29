"""Unidad de Contención (Level_6), a flat arena and ten room sockets.

All the coordinates in the map and its preview come from this layout.
The game supplies the elevator, generators and boss at runtime.
"""
from __future__ import annotations

from dataclasses import dataclass
import argparse
import math
from pathlib import Path
import xml.etree.ElementTree as ET

import rbx

REPO = Path(__file__).resolve().parents[2]

NAME = "Level_6"
DISPLAY = "Unidad de Contención"
ARENA = 50
RING_IN = 58
RING_OUT = 76
ROOF = 46.2
RING_HEIGHT = 15.6
ROOM_HEIGHT = 15.6
DOCK = (0., 6., 115.)
BAY = (-20., 20., RING_OUT, 138.)
PORTAL_HALF = 10.0
ARCH_HEIGHT = 13.0
INNER_FREE_RADIUS = 38.0
CONCRETE = (69, 77, 77)
CONCRETE_L = (91, 102, 102)
FLOOR = (68, 78, 79)
PANEL = (46, 57, 60)
GRAPHITE = (33, 39, 43)
PIPES = (78, 94, 95)
WHITE = (208, 223, 212)
TEAL = (104, 198, 189)
AMBER = (239, 181, 99)
RUST = (125, 65, 46)
THK = 1.2
HUE = {
    "N": (153, 155, 191),
    "E": (113, 192, 201),
    "S": (218, 178, 110),
    "W": (151, 193, 161),
}
SIDES = ("N", "E", "S", "W")
PADS = {"N":((0,-1),"z"),"E":((1,0),"x"),"S":((0,1),"z"),"W":((-1,0),"x")}

@dataclass(frozen=True)
class Zone:
    id: int
    name: str
    side: str
    center: float
    half: float
    depth: float
    equipment: str

    @property
    def key(self):
        return f"Sector{self.id:02d}"

    @property
    def doors(self):
        return self.center-8.4,self.center+8.4

    @property
    def socket(self):
        return local(self.side, self.center, RING_OUT+self.depth-4.8)

    @property
    def rect(self):
        a,b=local(self.side,self.center-self.half,RING_OUT),local(self.side,self.center+self.half,RING_OUT+self.depth)
        return (min(a[0],b[0]),max(a[0],b[0]),min(a[1],b[1]),max(a[1],b[1]))

ZONES = (
    Zone(1,"Muestreo","N",-35,18,35,"sample"),
    Zone(2,"Resonancia","N",35,18,35,"resonance"),
    Zone(3,"Observación","E",-45,16,35,"monitor"),
    Zone(4,"Refrigeración","E",0,17,36,"coolant"),
    Zone(5,"Diagnóstico","E",45,16,34,"calibrate"),
    Zone(6,"Respaldo","S",41,17,35,"battery"),
    Zone(7,"Reserva","S",-41,17,35,"storage"),
    Zone(8,"Ventilación","W",45,16,34,"fan"),
    Zone(9,"Filtrado","W",0,17,36,"filter"),
    Zone(10,"Archivo","W",-45,16,35,"archive"),
)

def local(side,u,v):
    if side=="N":
        return (u,-v)
    if side=="E":
        return (v,u)
    if side=="S":
        return (u,v)
    return (-v,u)

def face_yaw(nx,nz):
    return math.degrees(math.atan2(-nx,-nz))

def mul(c,f):
    return tuple(max(0,min(255,round(v*f))) for v in c)

def box(parent,name,rect,y0,y1,col,mat="SmoothPlastic", *, solid=True,query=None,shadow=True,alpha=0):
    x0,x1,z0,z1=rect
    return rbx.box(parent,name,x0,x1,y0,y1,z0,z1,col,mat,collide=solid,query=query,shadow=shadow,transparency=alpha)

def part(parent,name,pos,size,col,mat="SmoothPlastic", *, solid=False,shadow=False,yaw=0,shape=None):
    return rbx.part(parent,name,pos,size,col,mat,rot=rbx.rot_y(yaw),
                    collide=solid, query=solid, shadow=shadow, shape=shape)

def paint(parent,name,rect,color,mat="SmoothPlastic",height=.082):
    return box(parent,name,rect,height-.052,height,color,mat,solid=False,query=False,shadow=False)

def visible_line(parent,name,a,b,width,col,height=.069,mat="SmoothPlastic"):
    ax,az=a
    bx,bz=b
    x,z=(ax+bx)*.5,(az+bz)*.5
    yaw=math.degrees(math.atan2(-(bx-ax),-(bz-az)))
    return part(parent,name,(x,height,z),(width,.058,math.hypot(bx-ax,bz-az)),col,mat,yaw=yaw)

def marker_anchor(parent, name, pos, rot=0, attrs=None):
    return rbx.part(parent, name+"Anchor", pos, (.32,.32,.32), GRAPHITE,
                    collide=False, query=False, shadow=False, transparency=1,
                    rot=rbx.rot_y(rot), attrs=attrs)

def support(parent,name,p,rot=0,attrs=None):
    return rbx.attachment(marker_anchor(parent, name, p, rot, attrs), name, (0,0,0))

class Map:
    def __init__(self):
        self.model=rbx.model(None,NAME)
        self.model.attrs.update(DisplayName=DISPLAY, NavFloors="0", NavSpacing=6, EncounterKey="InvestigadorCorrupto")
        self.struct=rbx.folder(self.model,"Estructura")
        self.arena=rbx.model(self.model,"Arena_Contencion")
        self.ring=rbx.model(self.model,"Anillo_Servicio")
        self.sectors=rbx.folder(self.model,"Sectores")
        self.lift=rbx.model(self.model,"Anden_Ascensor")
        self.markers=rbx.folder(self.model,"Marcadores")
        self.signs=[]
        self.records=[]
        self.dock=rbx.part(self.model,"ElevatorDock",DOCK,(1,1,1),GRAPHITE,
                           rot=rbx.rot_y(180),collide=False,query=False,shadow=False,transparency=1)
        self.model.props["primary"]=self.dock
        self.bounds=rbx.part(self.model,"Bounds",(0,23.75,13.1),(228,53.5,260),GRAPHITE,
                             collide=False,query=False,shadow=False,transparency=1,
                             attrs=dict(self.model.attrs))
    def deck(self,parent,name,rect,palette=FLOOR,roof=None):
        box(parent,name,rect,-.82,0,palette)
        self.records.append((name,*rect))
        if roof:
            box(parent,name+"_Cubierta",rect,roof,roof+1.15,CONCRETE_L)
    def wall(self,parent,name,side,v,lo,hi,top,col=CONCRETE,gaps=(),thick=THK):
        def piece(tag,a,b,y0,y1):
            if b-a<.035 or y1-y0<.035:
                return
            u0=local(side,a,v-thick/2); u1=local(side,b,v+thick/2)
            rect=(min(u0[0],u1[0]),max(u0[0],u1[0]),min(u0[1],u1[1]),max(u0[1],u1[1]))
            box(parent,name+tag,rect,y0,y1,col)
        at=lo
        for i,(start,end,height) in enumerate(sorted(gaps)):
            assert lo<=start<end<=hi and start>=at,(name,lo,hi,gaps)
            piece(f"_Pano{i}",at,start,0,top)
            piece(f"_Dintel{i}",start,end,height,top)
            at=end
        piece("_Remate",at,hi,0,top)
    def sign(self,parent,name,p,width,height,normal,title,subtitle="",accent=TEAL):
        if not title:
            return
        yaw=face_yaw(*normal)
        body=part(parent,name,p,(width,height,.22),GRAPHITE,yaw=yaw,shadow=True)
        self.signs.append((body,title,subtitle,accent))
        return body
    def downlight(self,parent,name,pos,width,depth,col=WHITE,rng=23,b=.82,yaw=0,shadows=False):
        x,y,z=pos
        part(parent,name+"_Cuerpo",(x,y+.12,z),(width+.42,.34,depth+.36),GRAPHITE,shadow=True,yaw=yaw)
        obj=part(parent,name,(x,y-.105,z),(width,.13,depth),col,"Neon",yaw=yaw)
        rbx.light(obj,"SurfaceLight",col,b,rng,face="Bottom",angle=115,shadows=shadows)
        return obj

def outer_gaps(side):
    intervals=[]
    for r in ZONES:
        if r.side==side:
            intervals.extend((p-5.5,p+5.5,10.9) for p in r.doors)
    if side=="S":
        intervals.append((-14,14,13.45))
    return intervals

def framing_portal(m,parent,side,v,u,width,h,color,normal_sign=1):
    nx,nz=PADS[side][0]
    yaw=face_yaw(nx*normal_sign,nz*normal_sign)
    x,z=local(side,u,v)
    part(parent,"BastidorDintel",(x,h+.32,z),(width+.95,.62,.92),GRAPHITE,yaw=yaw,shadow=True)
    for n in (-1,1):
        px,pz=local(side,u+n*(width*.5-.16),v)
        part(parent,"BastidorJamba",(px,h*.49,pz),(.32,h*.98,.85),GRAPHITE,yaw=yaw,shadow=True)
        lx,lz=local(side,u+n*(width*.5-.26),v-.50*normal_sign)
        part(parent,"IndicadorVertical",(lx,h*.59,lz),(.10,h*.30,.065),color,"Neon",yaw=yaw)

def layout(m):
    m.deck(m.arena,"Piso_Arena",(-ARENA,ARENA,-ARENA,ARENA),FLOOR,ROOF)
    for side in SIDES:
        low=-ARENA-THK/2 if side in ("N","S") else -ARENA+THK/2
        high=-low
        m.wall(m.arena,"MuroArena_"+side,side,ARENA,low,high,ROOF,CONCRETE,
               gaps=[(-PORTAL_HALF,PORTAL_HALF,ARCH_HEIGHT)])
        a=local(side,-PORTAL_HALF,ARENA); b=local(side,PORTAL_HALF,RING_IN)
        rect=(min(a[0],b[0]),max(a[0],b[0]),min(a[1],b[1]),max(a[1],b[1]))
        m.deck(m.struct,"PasoArena_"+side,rect,mul(FLOOR,.9),RING_HEIGHT)
        if side in ("N","S"):
            for x in (-PORTAL_HALF,PORTAL_HALF):
                box(m.struct,"MuroPaso_"+side,(x-.58,x+.58,rect[2]+.60,rect[3]-.60),0,RING_HEIGHT,CONCRETE)
        else:
            for z in (-PORTAL_HALF,PORTAL_HALF):
                box(m.struct,"MuroPaso_"+side,(rect[0]+.60,rect[1]-.60,z-.58,z+.58),0,RING_HEIGHT,CONCRETE)
        low=-RING_IN-THK/2 if side in ("N","S") else -RING_IN+THK/2
        high=-low
        m.wall(m.ring,"ParedInterior_"+side,side,RING_IN,low,high,RING_HEIGHT,CONCRETE_L,
               gaps=[(-PORTAL_HALF,PORTAL_HALF,ARCH_HEIGHT)])
        low=-RING_OUT-THK/2 if side in ("N","S") else -RING_OUT+THK/2
        high=-low
        m.wall(m.ring,"ParedExterior_"+side,side,RING_OUT,low,high,RING_HEIGHT,CONCRETE,
               gaps=outer_gaps(side))
    m.deck(m.ring,"Piso_N",(-RING_OUT,RING_OUT,-RING_OUT,-RING_IN),mul(FLOOR,1.15),RING_HEIGHT)
    m.deck(m.ring,"Piso_S",(-RING_OUT,RING_OUT,RING_IN,RING_OUT),mul(FLOOR,1.15),RING_HEIGHT)
    m.deck(m.ring,"Piso_O",(-RING_OUT,-RING_IN,-RING_IN,RING_IN),mul(FLOOR,1.15),RING_HEIGHT)
    m.deck(m.ring,"Piso_E",(RING_IN,RING_OUT,-RING_IN,RING_IN),mul(FLOOR,1.15),RING_HEIGHT)
    box(m.model,"Platform",BAY,-1.4,0,mul(FLOOR,1.10))
    box(m.lift,"CubiertaAnden",BAY,18.3,19.5,CONCRETE)
    x0,x1,z0,z1=BAY
    for x in (x0,x1):
        box(m.lift,"MuroBahia", (x-.60,x+.60,z0+.60,z1),0,18.3,CONCRETE)
    box(m.lift,"MuroPosterior",(x0-.6,x1+.6,z1-.6,z1+.6),0,18.3,CONCRETE)
    for zone in ZONES:
        model=rbx.model(m.sectors,zone.key)
        model.attrs.update(SectorIndex=zone.id,SectorName=zone.name)
        m.deck(model,"Piso",zone.rect,mul(FLOOR,1.1+(zone.id%3)*.03),ROOM_HEIGHT)
        lo,hi=zone.center-zone.half,zone.center+zone.half
        m.wall(model,"ParedFondo",zone.side,RING_OUT+zone.depth,lo-.59,hi+.59,ROOM_HEIGHT,CONCRETE_L)
        for u,n in ((lo,"A"),(hi,"B")):
            first=local(zone.side,u-.59,RING_OUT+.60)
            last=local(zone.side,u+.59,RING_OUT+zone.depth-.60)
            rect=(min(first[0],last[0]),max(first[0],last[0]),min(first[1],last[1]),max(first[1],last[1]))
            box(model,"ParedLateral_"+n,rect,0,ROOM_HEIGHT,CONCRETE_L)
        dress_sector(m,model,zone)

def sector_box(parent,zone,name,u0,u1,v0,v1,y0,y1,col,solid=False,mat="SmoothPlastic"):
    a=local(zone.side,zone.center+u0,RING_OUT+v0)
    b=local(zone.side,zone.center+u1,RING_OUT+v1)
    rect=(min(a[0],b[0]),max(a[0],b[0]),min(a[1],b[1]),max(a[1],b[1]))
    return box(parent,name,rect,y0,y1,col,mat,solid=solid,query=solid,shadow=solid)

def dress_sector(m,model,zone):
    p=rbx.folder(model,"Equipo")
    accent=HUE[zone.side]
    ns=PADS[zone.side][0]
    nx,nz=(-ns[0],-ns[1])
    yaw=face_yaw(nx,nz)
    x,z=local(zone.side,zone.center,RING_OUT-.69)
    m.sign(model,"IdentificadorExterior",(x,12.75,z),26,2.7,(nx,nz),f"{zone.id:02d}   {zone.name.upper()}",accent=accent)
    for at in zone.doors:
        framing_portal(m,model,zone.side,RING_OUT,at,11,10.9,accent,-1)
        x,z=local(zone.side,at,RING_OUT+.64)
        m.sign(model,"SenalSalida",(x,11.95,z),9.8,1.45,ns,"ANILLO",accent=TEAL)
    for j,side in enumerate((-1,1)):
        x,z=local(zone.side,zone.center+side*9.0,RING_OUT+13.8)
        m.downlight(model,f"FluorescenteSector{j}",(x,14.91,z),2,14.5,WHITE,25,1.22,
                    yaw=90 if zone.side in ("E","W") else 0)
    mx,mz=zone.socket
    support(model,"MachineSpawn",(mx,0,mz),rot=yaw,attrs={"SectorIndex":zone.id,"SectorName":zone.name})
    pad=zone.depth-4.8
    sector_box(p,zone,"BandejaMarcada",-5,5,pad-4.1,pad+3.3,.024,.08,mul(accent,.58))
    for x in (-5.0,4.78):
        sector_box(p,zone,"CantoPuesto",x,x+.22,pad-4.08,pad+3.15,.081,.13,accent)
    sector_box(p,zone,"CantoPuestoFrontal",-4.66,4.66,pad-4.08,pad-3.88,.081,.13,accent)
    for u in (-8.4,8.4):
        sector_box(p,zone,"Umbral",u-4.85,u+4.85,1.0,1.31,.028,.08,mul(accent,.82))
    sector_box(p,zone,"PanelPosterior",-7.1,7.1,zone.depth-.635,zone.depth-.51,2.0,10.6,PANEL)
    sx,sz=local(zone.side,zone.center,RING_OUT+zone.depth-.76)
    m.sign(model,"MarcadorDeEnergia",(sx,8.65,sz),11.2,1.9,(nx,nz),"PUESTO DE ENERGÍA",accent=accent)
    sector_box(p,zone,"CinturonPared",-zone.half+.85,zone.half-.85,zone.depth-.67,zone.depth-.605,.8,2.0,mul(CONCRETE,.58))

    # Cabinets have a full-height footprint, with open space between them and the generator.
    for sign in (-1,1):
        a=zone.half-2.35
        u=sign*a
        lo,hi=u-1.67,u+1.67
        base=12.8 if sign<0 else 19.8
        length=13 if zone.equipment in ("filter","archive","storage","battery") else 10.7
        color=mul(CONCRETE,.87) if sign<0 else PANEL
        sector_box(p,zone,"Carcasa",lo,hi,base,base+length,0,11.25,color,True)
        sector_box(p,zone,"ZocaloChoque",lo-.22,hi+.22,base+.4,base+length-.4,.23,.63,GRAPHITE)
        front=hi+.045 if sign<0 else lo-.15
        for i in range(3):
            depth=base+1.75+i*(length-3.5)/2
            sector_box(p,zone,"Registro",front,front+.13,depth-1.38,depth+1.38,2.0,9.5,mul(CONCRETE_L,.85))
            sector_box(p,zone,"VentanaEquipo",front-.045,front+.18,depth-1.02,depth+1.00,6.54,8.02,GRAPHITE)
            sector_box(p,zone,"EstadoEquipo",front-.062,front+.196,depth-.77,depth+.78,7.28,7.47,accent,mat="Neon")
            for j in range(4):
                v=depth-.89+j*.44
                sector_box(p,zone,"PersianaEquipo",front-.065,front+.21,v,v+.146,2.8,5.3,mul(GRAPHITE,.92))
        sector_box(p,zone,"BandaEquipo",lo-.03,hi+.03,base+.86,base+length-.85,10.1,10.36,mul(accent,.7))
    # Every sector has a distinct assembly at the back, above the socket.
    fx=rbx.folder(model,"Identidad")
    fdepth=zone.depth-1.1
    c=accent
    def slab(name,u0,u1,v0,v1,a,b,col,mat="SmoothPlastic"):
        return sector_box(fx,zone,name,u0,u1,v0,v1,a,b,col,False,mat)
    if zone.equipment in ("coolant","filter","sample"):
        for i,xoff in enumerate((-11,-8.5,8.5,11)):
            x,z=local(zone.side,zone.center+xoff,RING_OUT+fdepth-1.20)
            rbx.cylinder_y(fx,"Columna_"+str(i),(x,7.55,z),9.0,1.75,mul(c,.72),
                                 collide=False,query=False,shadow=True)
            rbx.cylinder_y(fx,"TapaFria",(x,12.12,z),.62,1.98,GRAPHITE,collide=False,query=False,shadow=True)
            rbx.cylinder_y(fx,"IndicadorFrio",(x,11.61,z),.26,1.94,c,"Neon",collide=False,query=False,shadow=False)
        slab("Colector",-12,12,fdepth-1.61,fdepth-.95,12.84,13.30,mul(c,.69))
    elif zone.equipment in ("monitor","calibrate","resonance"):
        for i,ox in enumerate((-10.5,-7.6,7.60,10.5)):
            slab("CajaPantalla",ox-1.18,ox+1.18,fdepth-.38,fdepth+.38,6.3,10.7,GRAPHITE)
            slab("VidrioPantalla",ox-.91,ox+.91,fdepth-.46,fdepth-.39,7.6,9.91,mul(c,.64))
            for k in range(i%3+2):
                slab("Lectura",ox-.65,ox-.65+.26+.12*k,fdepth-.50,fdepth-.475,8.1+k*.38,8.31+k*.38,c,"Neon")
        slab("TravesanoPantalla",-13.0,13.0,fdepth-.53,fdepth+.28,11.3,11.74,GRAPHITE)
    elif zone.equipment=="fan":
        for off in (-9.5,9.5):
            x,z=local(zone.side,zone.center+off,RING_OUT+fdepth-.40)
            part(fx,"CuerpoVentilador",(x,8.22,z),(4.7,6.0,.61),GRAPHITE,yaw=yaw,shadow=True)
            for k in range(6):
                tx,tz=local(zone.side,zone.center+off,RING_OUT+fdepth-.76)
                part(fx,"Aleta",(tx,6.12+k*.73,tz),(3.87,.16,.15),mul(c,.68),yaw=yaw)
    else:
        for ox in (-10,10):
            slab("PanelReserva",ox-2.2,ox+2.2,fdepth-.51,fdepth+.17,4.8,10.75,GRAPHITE)
            for k in range(5):
                slab("Lamina",ox-1.75,ox+1.75,fdepth-.59,fdepth-.53,5.6+k*.96,6.13+k*.96,
                     mul(c,.45+.04*(k%3)))
            slab("EstadoReserva",ox-.43,ox+.43,fdepth-.71,fdepth-.64,10.18,10.46,c,"Neon")

def dress_arena(m):
    art=rbx.folder(m.arena,"Contencion")
    floor=rbx.folder(art,"Demarcacion")
    for axis in (-36,-24,-12,0,12,24,36):
        paint(floor,"JuntaX",(axis-.035,axis+.035,-48,48),mul(FLOOR,.75))
        paint(floor,"JuntaZ",(-48,48,axis-.035,axis+.035),mul(FLOOR,.75),height=.085)
    for r,color,width,ig in ((23.8,(106,99,82),.35,0),(28.9,mul(AMBER,.71),.49,1),(33.0,(73,103,100),.22,2)):
        for i in range(64):
            a=(i+.10)*math.tau/64
            b=(i+.91)*math.tau/64
            col=color if (i%8!=0 or ig!=1) else (112,111,100)
            visible_line(floor,"ArcoContencion",(r*math.cos(a),r*math.sin(a)),(r*math.cos(b),r*math.sin(b)),width,col,
                         height=.075+ig*.014)
    for i in range(8):
        a=i*math.tau/8
        x,z=math.cos(a),math.sin(a)
        for k in range(2):
            visible_line(floor,"MarcaBorde",((26+k*.68)*x,(26+k*.68)*z),((27.9+k*.68)*x,(27.9+k*.68)*z),
                         .36,mul(AMBER,.67),height=.090+k*.005)
    for dx,dz in ((-1,-1),(1,-1),(-1,1),(1,1)):
        x,z=35.6*dx,34.5*dz
        cover=rbx.model(art,"BlindajePerimetral")
        box(cover,"Masa",(x-3.95,x+3.95,z-1.62,z+1.62),0,11.8,GRAPHITE)
        box(cover,"Base",(x-4.15,x+4.15,z-1.82,z+1.82),.25,.62,CONCRETE_L,solid=False)
        for s in (-1,1):
            px,pz=x+s*3.18,z-dz*1.69
            part(cover,"Cantonera",(px,6.0,pz),(1.07,11.03,.23),PANEL)
            part(cover,"BandaProteccion",(px,4.1,pz-dz*.139),(.41,.44,.064),AMBER,"Neon")
        for y in (2.32,7.12,10.28):
            part(cover,"Nervadura",(x,y,z-dz*1.701),(5.16,.22,.17),CONCRETE_L)
    for side in SIDES:
        nx,nz=tuple(-x for x in PADS[side][0])
        yaw=face_yaw(nx,nz)
        framing_portal(m,art,side,ARENA,0,20,ARCH_HEIGHT,AMBER,-1)
        x,z=local(side,0,ARENA-.76)
        cap={"N":"CONTENCIÓN","E":"SECTORES 03–05","S":"ASCENSOR · SECTORES 06–07","W":"SECTORES 08–10"}[side]
        extra="CÁMARA DEL INVESTIGADOR" if side=="N" else "ANILLO DE SERVICIO"
        m.sign(art,"RotuloArena",(x,17.39,z),23.8,4.78,(nx,nz),cap,extra,TEAL)
        for u in (-39.0,-25.0,25.0,39.0):
            x,z=local(side,u,ARENA-.665)
            for y,h,w,c in ((3.77,6.9,11.1,PANEL),(14.5,11.88,10.75,mul(CONCRETE,1.13)),
                            (31.5,20.8,10.35,PANEL)):
                part(art,"PañoInterior",(x,y,z),(w,h,.30),c,yaw=yaw,shadow=True)
            art1,art2=local(side,u,ARENA-1.05)
            part(art,"MarcoObservacion",(art1,29.95,art2),(8.8,8.5,.82),GRAPHITE,yaw=yaw,shadow=True)
            x1,z1=local(side,u,ARENA-1.51)
            part(art,"CristalOscuro",(x1,30.06,z1),(7.06,6.33,.30),(53,85,90),yaw=yaw)
            part(art,"TraviesaCristal",(x1,28.57,z1), (7.25,.28,.47),PANEL,yaw=yaw)
            p=part(art,"VisorLuz",(x1,32.94,z1), (6.62,.17,.48),TEAL,"Neon",yaw=yaw)
            rbx.light(p,"PointLight",TEAL,.27,8.5)
        for u in (-46,-32,-17,17,32,46):
            x,z=local(side,u,ARENA-1.01)
            part(art,"PilastroPared",(x,22.45,z),(1.48,44.9,.78),mul(CONCRETE_L,.84),yaw=yaw,shadow=True)
            x,z=local(side,u,ARENA-1.52)
            part(art,"CanalVertical",(x,12.1,z),(.74,20.12,.28),GRAPHITE,yaw=yaw,shadow=True)
            part(art,"ReflejoCanal",(x,9.05,z),(.09,8.9,.34),mul(AMBER,.72),"Neon",yaw=yaw)
        framing_portal(m,art,side,RING_IN-.68,0,20,ARCH_HEIGHT,TEAL,1)
    for x in (-29,0,29):
        part(art,"VigaSuperior",(x,45.48,0),(2.22,1.06,97.3),PANEL,shadow=True)
        for z in (-30,0,30):
            part(art,"SoporteLuzCenital",(x,44.56,z),(2.55,1.22,2.18),GRAPHITE,shadow=True)
            m.downlight(art,"LuzAlta",(x,43.77,z),2.12,11.6,WHITE,53,1.96,shadows=False)
    anchor = marker_anchor(m.markers, "BossSpawn", (0,0,0), rot=180, attrs={"Template":"Investigador_Corrupto"})
    rbx.attachment(anchor, "BossSpawn", (0,0,0))
    rbx.attachment(anchor, "Patrol5", (0,0,0))
    rbx.part(m.markers,"BossArena",(0,21,0),(86,42,86),GRAPHITE,collide=False,query=False,shadow=False,
             transparency=1,attrs={"PivotRadius":18.0,"ClearHeight":42.0,"ClawVisualRadius":20.9})
    for side in SIDES:
        x,z=local(side,0,ARENA-4)
        support(m.markers,"ArenaGate"+side,(x,0,z))

def dress_ring(m):
    deco=rbx.folder(m.ring,"Senaletica")
    for side in SIDES:
        nx,nz=PADS[side][0]
        yaw=face_yaw(nx,nz)
        for p in (-65,-48,-31,-14,14,31,48,65):
            x,z=local(side,p,(RING_IN+RING_OUT)*.5)
            m.downlight(deco,"FluorescenteAnillo",(x,14.93,z),1.5,10.2,WHITE,27,1.18,yaw=90 if side in ("N","S") else 0)
        for sign in (-1,1):
            a=local(side,sign*12,RING_IN+4)
            b=local(side,sign*66,RING_IN+4)
            visible_line(deco,"GuiaArena",a,b,.29,mul(TEAL,.70),height=.089)
        for u in (-58,-45,-32,-20,20,32,45,58):
            x,z=local(side,u, RING_IN+1.24)
            part(deco,"ZocaloAnillo",(x,1.36,z),(10.3,.91,.49),PANEL,yaw=yaw)
        x,z=local(side,0,RING_IN+.69)
        m.sign(deco,"VueltaArena",(x,12.31,z),17,2.4,(nx,nz),"ARENA DE CONTENCIÓN",accent=AMBER)
        x,z=local(side,0,RING_IN+2.18)
        paint(deco,"FranjaUmbral",(x-1.8,x+1.8,z-1.8,z+1.8),mul(AMBER,.55),height=.081)
    patrols=[(0,-44),(44,0),(0,44),(-44,0),(0,0),(-63,-64),(64,-64),(-64,64),(64,64),
             (0,67),(0,-67),(-67,0),(67,0),(0,83),(0,96)]
    for i,(x,z) in enumerate(patrols,1):
        if i != 5:  # Patrol5 shares the boss spawn anchor in the centre.
            support(m.markers,"Patrol"+str(i),(x,0,z))

def dress_lift(m):
    p=rbx.folder(m.lift,"Acabado")
    for z in (81.2,91.2,103.2,118.0,132.0):
        lo=5.9 if z<100 else 8
        m.downlight(p,"LuzAnden",(0,17.46,z),lo,1.4,WHITE,28,1.10)
    for s in (-1,1):
        x=s*18.98
        part(p,"EstructuraRiel",(x,4.61,114.4),(.64,8.62,44.13),PANEL,shadow=True)
        part(p,"Riel",(x-s*.40,3.95,114.4),(.29,.51,41.37),PIPES,shadow=True)
        part(p,"TestigoRiel",(x-s*.61,4.21,103),(.097,.12,11.05),mul(TEAL,.78),"Neon")
        for z in (82.9,95.9,106.2,123.5,135.4):
            part(p,"SoporteVertical",(s*19.04,8.43,z),(1.29,16.72,1.15),GRAPHITE,shadow=True)
            part(p,"TestigoLateral",(s*18.30,8.67,z),(.13,3.84,.44),AMBER,"Neon")
    for x in (-15.1,15.1):
        paint(p,"LimiteAcople",(x-.12,x+.12,98.2,135.3),mul(AMBER,.63),height=.089)
    for x in (-16.2,16.2):
        for i in range(7):
            z=98.71+i*2.05
            part(p,"FranjaSeguridad",(x,.087,z),(.38,.066,1.25),mul(AMBER,.73),yaw=36)
    for z in (80,86,92):
        for s in (-1,1):
            visible_line(p,"FlechaAnden",(s*1.6,z-.83),(0,z+.60),.18,mul(TEAL,.82),height=.085)
    m.sign(p,"RotuloAnden",(0,15.52,97.65),22.7,3.43,(0,-1),"ASCENSOR","BAHÍA DE ACOPLE",TEAL)
    part(p,"EstructuraCartel",(0,17.68,97.70),(25.5,1.12,1.40),GRAPHITE,shadow=True)
    for side in (-1,1):
        m.sign(p,"RetornoAnillo",(side*18.28,11.70,83.8),12.2,2.1,(-side,0),"ANILLO DE SERVICIO",accent=TEAL)

def xml_text(parent,cls,name):
    it=ET.SubElement(parent,"Item",{"class":cls, "referent": f"{parent.attrib['referent']}_{name}"})
    p=ET.SubElement(it,"Properties")
    rbx._s(p,"string","Name",name)
    return it,p

def uv(props,kind,key,values):
    node=ET.SubElement(props,kind,name=key)
    names=("X","Y") if kind=="Vector2" else ("XS","XO","YS","YO")
    for n,v in zip(names,values):
        ET.SubElement(node,n).text=str(v)

def add_sign(xml,title,subtitle,accent):
    surf,p=xml_text(xml,"SurfaceGui","Rotulo")
    rbx._s(p,"token","Face","5")
    rbx._s(p,"token","SizingMode","0")
    rbx._s(p,"float","LightInfluence","0.24")
    rbx._s(p,"float","MaxDistance","96")
    uv(p,"Vector2","CanvasSize",(780,240))
    _,label=xml_text(surf,"TextLabel","Nombre")
    uv(label,"UDim2","Size",(.95,0,.59 if subtitle else .86,0))
    uv(label,"UDim2","Position",(.025,0,.04 if subtitle else .06,0))
    rbx._s(label,"bool","TextScaled","true")
    rbx._s(label,"token","Font","36")
    rbx._s(label,"float","BackgroundTransparency","1")
    rbx._s(label,"string","Text",title)
    rbx._c3(label,"TextColor3",WHITE)
    if subtitle:
        _,q=xml_text(surf,"TextLabel","Detalle")
        uv(q,"UDim2","Size",(.90,0,.27,0))
        uv(q,"UDim2","Position",(.05,0,.65,0))
        rbx._s(q,"bool","TextScaled","true")
        rbx._s(q,"token","Font","41")
        rbx._s(q,"float","BackgroundTransparency","1")
        rbx._s(q,"string","Text",subtitle)
        rbx._c3(q,"TextColor3",accent)

def create():
    m=Map()
    layout(m)
    dress_arena(m)
    dress_ring(m)
    dress_lift(m)
    return m

def export(m,path):
    rbx.write_rbxmx(m.model,str(path),m.dock)
    xml=ET.parse(path)
    id_map={item.get("referent"):item for item in xml.iter("Item")}
    for b,title,sub,c in m.signs:
        add_sign(id_map[b.props["_ref"]],title,sub,c)
    xml.write(path,encoding="unicode",short_empty_elements=True)
    with path.open("a") as f:
        f.write("\n")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Exporta la Unidad de Contención a Roblox.")
    parser.add_argument("output", type=Path, nargs="?", default=REPO / "assets_build/exports/Level_6.rbxmx")
    args = parser.parse_args()
    model = create()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    export(model, args.output)
    print(f"{args.output} · {len(ZONES)} sectores")
