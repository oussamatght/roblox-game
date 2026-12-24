# Draws the manga panels of Config/Manga (phase E54). Usage from the project root: python tools/manga/panels.py [names]
# Source photos: assets/manga/photos (posed 3D models of this project on a magenta set). Output: assets/manga/<name>.png,
# uploaded once with Studio's image upload; the ids are in src/ReplicatedStorage/Shared/Config/Manga.luau.
from page import *
def eye(d,S,x,y,w,h,look=0,angry=0,side=1,fill=255):
    """manga eye: heavy upper lash, tall iris with a highlight, thin lower line; side 1 = outer corner on the right"""
    P=lambda a,b:((x+a*w*side)*S,(y+b*h)*S)
    d.polygon([P(-.5,.12-angry*.0),P(-.25,-.38),P(.2,-.5),P(.55,-.18),P(.42,.38),P(-.3,.42)],fill=fill)
    ix=x+look*w*.18; d.ellipse([(ix-w*.21)*S,(y-h*.46)*S,(ix+w*.21)*S,(y+h*.42)*S],fill=0); d.ellipse([(ix-w*.13)*S,(y-h*.34)*S,(ix+w*.02)*S,(y-h*.06)*S],fill=255)
    d.polygon([P(-.58,.12),P(-.3,-.42),P(.2,-.6),P(.72,-.3),P(.56,-.1),P(.2,-.36),P(-.22,-.2)],fill=0)
    d.line([P(-.25,.47),P(.35,.45)],fill=0,width=max(1,int(S*1.6)))
def brow(d,S,x0,y0,x1,y1,w=7): d.polygon([(x0*S,(y0-w*.5)*S),(x1*S,(y1-w*.15)*S),(x1*S,(y1+w*.15)*S),(x0*S,(y0+w*.5)*S)],fill=0)
from multiprocessing import Pool
OUT={}
def panel(f): OUT[f.__name__]=f; return f
SK=dict(mid=.27,light=.47)
def poly(im,pts,v): return draw(im,lambda d,S:d.polygon([(x*S,y*S) for x,y in pts],fill=v))
def city(im,base,hmin,hmax,val=0,seed=1,win=None,w=(40,110),broken=True,rim=None):
    """broken skyline: jagged tops, bent steel, lit windows"""
    R=random.Random(seed)
    def f(d,S):
        x=-30
        while x<W+30:
            bw=R.uniform(*w); bh=R.uniform(hmin,hmax); top=base-bh; p=[(x,H+5),(x,top)]
            n=R.randint(2,5)
            for i in range(1,n): p.append((x+bw*i/n,top+(R.uniform(0,.35)*bh if broken and R.random()<.7 else 0)))
            p+=[(x+bw,top+R.uniform(0,.12)*bh),(x+bw,H+5)]; q=[(a*S,b*S) for a,b in p]; d.polygon(q,fill=val)
            if rim is not None: d.line(q[1:-1],fill=rim,width=3*S)
            if broken and R.random()<.5: a=x+bw*R.random(); d.line([(a*S,(top+20)*S),((a+R.uniform(-14,14))*S,(top-R.uniform(10,40))*S)],fill=val if rim is None else rim,width=2*S)
            if win is not None:
                yy=top+bh*.38
                while yy<base+60:
                    xx=x+8
                    while xx<x+bw-12:
                        if R.random()<.33: d.rectangle([xx*S,yy*S,(xx+7)*S,(yy+10)*S],fill=win)
                        xx+=15
                    yy+=20
            x+=bw+R.uniform(-4,16)
    return draw(im,f)
def moon(im,x,y,r,v=255,ring=True):
    def f(d,S): d.ellipse([(x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S],fill=v)
    im=draw(im,f); 
    if ring:
        s=screen(.16,9); m=Image.new('L',(W,H),0); ImageDraw.Draw(m).ellipse([x-r*.55,y-r*.7,x+r*.1,y-r*.05],fill=255); ImageDraw.Draw(m).ellipse([x+r*.1,y+r*.1,x+r*.6,y+r*.55],fill=255)
        if v: im.paste(s,(0,0),m)
    return im
def rays(c=(.5,.8),n=26,v=0,seed=4): return focus(c,150+n,.34,seed=seed+n)
def smoke(im,x,y,r,n=9,seed=1,fill=255,line=0,rise=1.1):
    R=random.Random(seed); B=[(x+R.uniform(-.8,.8)*r*(i/n*.7+.5),y-i*r*rise/2.4,r*R.uniform(.6,1.05)*(1+i*.07)) for i in range(n)]
    def f(d,S):
        for a,b,q in B: d.ellipse([(a-q-3)*S,(b-q-3)*S,(a+q+3)*S,(b+q+3)*S],fill=line)
        for a,b,q in B: d.ellipse([(a-q)*S,(b-q)*S,(a+q)*S,(b+q)*S],fill=fill)
        for a,b,q in B: d.arc([(a-q*.7)*S,(b-q*.7)*S,(a+q*.6)*S,(b+q*.6)*S],20,130,fill=line,width=2*S)
    return draw(im,f)
def boom(im,x,y,r,seed=3):
    im=draw(im,lambda d,S:star(d,S,x,y,r*1.25,18,seed,0,0,4,.62)); return draw(im,lambda d,S:(star(d,S,x,y,r*1.1,18,seed,255,0,5,.6),star(d,S,x,y,r*.55,12,seed+1,255,0,3,.55)))
def flash(im,x,y,r,a=0): return draw(im,lambda d,S:star(d,S,x,y,r,9,7,255,0,5,.32))
@panel
def aegis():
    b=lighten(flat(0),neg(screen(.55,grad='down'))); b=moon(b,705,205,170); b=city(b,430,40,150,0,5,None,(50,120),rim=255)
    def f(d,S):
        for x0,x1,t in ((500,560,120),(575,690,60),(705,760,170),(430,490,235)): d.polygon([(x0*S,600*S),(x0*S,(t+22)*S),((x0+10)*S,t*S),((x1-10)*S,t*S),(x1*S,(t+22)*S),(x1*S,600*S)],fill=0); d.line([(x0*S,600*S),(x0*S,(t+22)*S),((x0+10)*S,t*S),((x1-10)*S,t*S),(x1*S,(t+22)*S),(x1*S,600*S)],fill=255,width=3*S)
        d.line([(632*S,60*S),(632*S,-10*S)],fill=0,width=6*S)
        for i in range(9):
            for j in range(3): d.rectangle([(596+j*28)*S,(96+i*34)*S,(608+j*28)*S,(112+i*34)*S],fill=255 if (i*j+i)%3 else 0)
        d.polygon([(0,600*S),(0,520*S),(300*S,470*S),(1024*S,500*S),(1024*S,600*S)],fill=0); d.line([(0,520*S),(300*S,470*S),(1024*S,500*S)],fill=255,width=3*S)
    return draw(b,f)
@panel
def lena():
    b=mult(rays((.5,.42),30),screen(.3,grad='radial')); return put(b,cut('lena',1.5,(.5,.66),glow=True,**SK),halo=6)
@panel
def halv():
    b=lighten(flat(0),neg(screen(.75,grad='radial'))); b=put(b,cut('halv',1.6,(.5,.64),**SK),halo=4); return b
@panel
def kess(): return put(focus((.47,.4),210,.4),cut('kess',1.5,(.5,.72),**SK))
@panel
def horde():
    b=lighten(flat(0),focus((.5,.4),120,.25,black=False,seed=8)); b=city(b,330,60,190,0,9,rim=255); return put(b,cut('horde',1.12,(.5,.58),mid=.3,light=.52),halo=4)
@panel
def voss():
    b=mult(screen(.42,grad='down'),flat(255)); b=city(b,300,40,170,255,11,rim=0); b=put(b,cut('voss',1.45,(.55,.66),black=.13,**SK)); return voss_face(b)
def voss_face(b):
    def f(d,S):
        d.ellipse([556*S,146*S,606*S,184*S],fill=255); d.ellipse([616*S,146*S,656*S,184*S],fill=255)
        eye(d,S,580,166,34,17,.5,0,-1); eye(d,S,636,167,28,16,.1,0,1)
        brow(d,S,612,158,560,146,8); brow(d,S,622,158,660,148,8)
        d.line([(612*S,170*S),(616*S,188*S),(608*S,191*S)],fill=0,width=2*S)
        d.line([(592*S,207*S),(614*S,205*S),(626*S,208*S)],fill=0,width=3*S)
        d.line([(553*S,172*S),(578*S,200*S)],fill=0,width=3*S); [d.line([((x+4)*S,(y-3)*S),((x-4)*S,(y+3)*S)],fill=0,width=2*S) for x,y in ((558,178),(565,186),(572,194))]
    return draw(b,f)
@panel
def squad():
    b=moon(screen(.3,grad='up'),512,330,215,ring=False); b=city(b,430,50,170,0,14,255); b=draw(b,lambda d,S:d.rectangle([0,455*S,W*S,H*S],fill=255)); b=mult(b,speed(40,0,seed=9,hole=.8)); return put(b,cut('squad',1.55,(.5,.6)),halo=6)
@panel
def echo(): return put(mult(screen(.55,grad='up'),flat(255)),cut('echo',1.3,(.45,.66),**SK))
@panel
def save():
    b=speed(170,-4,hole=.25); b=put(b,cut('save',1.6,(.5,.56),mid=.3,light=.5)); return flash(b,430,212,74)
@panel
def kess2():
    b=lighten(flat(0),neg(screen(.6,grad='up'))); return put(b,cut('kess2',1.4,(.42,.66),**SK),halo=5)
@panel
def okafor():
    b=mult(screen(.25,grad='down'),flat(255)); return put(b,cut('okafor',1.4,(.5,.66),**SK))
@panel
def tanaka(): return put(rays((.5,.6),24),cut('tanaka',1.45,(.5,.64),**SK),halo=9)
@panel
def heli():
    b=moon(screen(.5,grad='up'),300,190,150); b=city(b,520,90,260,0,21,255); b=smoke(b,860,400,48,9,5); b=put(b,cut('heli',1.45,(.52,.42),mid=.3,light=.5),halo=6)
    return draw(b,lambda d,S:(d.line([(270*S,120*S),(720*S,64*S)],fill=0,width=7*S),d.line([(320*S,60*S),(670*S,122*S)],fill=0,width=4*S)))
@panel
def wrench():
    b=mult(screen(.38,grad='up'),flat(255)); return put(b,cut('wrench',1.2,(.5,.55),mid=.3,light=.5),halo=6)
@panel
def tank():
    b=focus((.62,.45),190,.3,seed=4); b=put(b,cut('tank',1.45,(.5,.55),mid=.3,light=.5),halo=5); return boom(b,640,250,95)
@panel
def signal():
    b=lighten(flat(0),focus((.5,.36),160,.3,black=False)); b=put(b,cut('signal',1.8,(.5,.66),black=.1,glow=True,**SK),halo=8); return b
@panel
def lenaface():
    b=lighten(flat(0),neg(screen(.9,grad='radial'))); return put(b,cut('lface',1.25,(.5,.56),black=.2,glow=True,mid=.3,light=.5),halo=0)
@panel
def proto():
    b=lighten(flat(0),neg(screen(.95,grad='radial'))); b=focus((.5,.3),150,.42,seed=12); b=sil(b,cut2('proto_m','proto_f',1.75)[0],0); b=draw(b,lambda d,S:[d.polygon([(x*S,y*S) for x,y in q],fill=255) for q in (((478,96),(505,108),(482,114)),((546,96),(519,108),(542,114)))]); return put(b,cut2('proto_m','proto_f',1.75)[1],halo=6)
def cut2(m,f,z,at=(.5,.55),**k):
    """two layers taken with the same camera, kept in register: the monster is centred, the person keeps the offset"""
    im=load(m); a=np.asarray(im,float); r,g,bb=a[...,0],a[...,1],a[...,2]; M=~((r>150)&(bb>150)&(g<np.minimum(r,bb)*.62)); ys,xs=np.where(M); s=z*W/im.width; ox=at[0]-(xs.min()+xs.max())/2*s/W; oy=at[1]-(ys.min()+ys.max())/2*s/H
    im2=load(f); a=np.asarray(im2,float); r,g,bb=a[...,0],a[...,1],a[...,2]; M=~((r>150)&(bb>150)&(g<np.minimum(r,bb)*.62)); ys,xs=np.where(M); fx=(xs.min()+xs.max())/2*s/W+ox; fy=(ys.min()+ys.max())/2*s/H+oy
    return cut(m,z,at,**k),cut(f,z,(fx,fy),glow=True,**{**SK,**k})
@panel
def halv2():
    m,f=cut2('halv_m','halv_f',1.45,(.5,.5)); b=rays((.5,.45),34); b=sil(b,m,0); return put(b,f,halo=7)
@panel
def aim(): return put(focus((.47,.3),220,.36,seed=6),cut('aim',1.5,(.5,.74),**SK))
@panel
def cure():
    b=mult(rays((.5,.5),40),screen(.35,grad='radial')); return put(b,cut('cure',1.6,(.5,.56),glow=True,mid=.27,light=.47),halo=6)
@panel
def seal():
    b=flat(255); b=moon(screen(.55,grad='up'),512,250,10,ring=False); b=smoke(b,512,360,120,11,8); b=boom(b,512,330,150,9); b=draw(b,lambda d,S:d.polygon([(0,H*S),(0,430*S),(250*S,405*S),(512*S,440*S),(790*S,400*S),(W*S,435*S),(W*S,H*S)],fill=0)); return put(b,cut('seal',1.6,(.5,.62)),halo=6)
@panel
def burn():
    b=lighten(flat(0),neg(screen(.7,grad='up'))); b=smoke(b,210,430,70,10,3); b=smoke(b,820,440,80,11,6); b=boom(b,210,440,80,5); b=boom(b,820,440,95,8); b=city(b,470,40,150,0,31,rim=255)
    b=draw(b,lambda d,S:[(d.polygon([((x)*S,y*S),((x-46)*S,(y-10)*S),((x-30)*S,y*S),((x-46)*S,(y+10)*S)],fill=255),d.line([((x-46)*S,y*S),((x-230)*S,(y-26)*S)],fill=255,width=3*S)) for x,y in ((420,90),(560,60),(700,110))]); return put(b,cut('burn',1.7,(.5,.66)),halo=6)
@panel
def umbra():
    b=lighten(flat(0),focus((.5,.3),130,.3,black=False,seed=15)); b=city(b,420,30,120,0,41,rim=255); b=draw(b,lambda d,S:(d.polygon([(470*S,600*S),(498*S,40*S),(512*S,-20*S),(526*S,40*S),(554*S,600*S)],fill=0),d.line([(470*S,600*S),(498*S,40*S),(512*S,-20*S),(526*S,40*S),(554*S,600*S)],fill=255,width=4*S))); return put(b,cut('origin',1.35,(.72,.66),black=.2),halo=5)
@panel
def group():
    b=mult(focus((.5,.5),230,.62,seed=33),screen(.3,grad='down')); b=city(b,470,20,90,0,51,rim=255); b=draw(b,lambda d,S:d.rectangle([0,500*S,W*S,H*S],fill=255)); return put(b,cut('group',1.62,(.5,.62),mid=.3,light=.5),halo=6)
# E65: one drawing of the landmark (w<n>) and one of the boss (b<n>) of every world; photos from the studio in Play
def place_(w):
    k=w%6; n='w%d'%w
    if k==0: b=moon(lighten(flat(0),neg(screen(.6,grad='down'))),760,170,120); b=city(b,520,20,110,0,60+w,rim=255)
    elif k==1: b=mult(rays((.5,.35),20+w),screen(.25,grad='down')); b=city(b,500,20,90,0,60+w,rim=255)
    elif k==2: b=lighten(flat(0),focus((.5,.4),120,.4,black=False,seed=w)); b=smoke(b,140,520,70,9,w); b=smoke(b,900,520,70,9,w+3)
    elif k==3: b=mult(flat(255),screen(.42,grad='down')); b=moon(b,240,170,100); b=city(b,520,20,90,0,60+w,rim=255)
    elif k==4: b=lighten(flat(0),neg(screen(.75,grad='up'))); b=moon(b,512,250,215)
    else: b=mult(focus((.5,.4),200,.5,seed=w),screen(.2,grad='down'))
    b=draw(b,lambda d,S:(d.rectangle([0,520*S,W*S,H*S],fill=255),d.line([(0,520*S),(W*S,520*S)],fill=0,width=3*S)))
    return put(b,cut(n,fit(n,.9),(.5,.5),fine=True,mid=.34,light=.56),halo=5)
def boss_(w):
    n='b%d'%w; k=w%4
    if k==0: b=lighten(flat(0),focus((.5,.42),170,.36,black=False,seed=w+70)); b=city(b,520,30,150,0,80+w,rim=255)
    elif k==1: b=focus((.5,.42),210,.4,seed=w+70); b=boom(b,190,430,90,w); b=boom(b,850,410,80,w+2)
    elif k==2: b=lighten(flat(0),speed(130,-12,False,seed=w)); b=smoke(b,170,540,80,9,w); b=smoke(b,860,540,80,9,w+5)
    else: b=mult(focus((.5,.4),190,.42,seed=w+70),screen(.3,grad='down')); b=city(b,540,40,170,0,80+w,rim=255)
    thin=w in (3,7,12); key=.36 if thin else .62  # pale, thin bodies: a strict colour key keeps bones and blades
    return put(b,cut(n,fit(n,.95 if thin else 1.02,key=key),(.5,.53),fine=thin,key=key,black=.13,mid=.31,light=.52),halo=6)
for _w in range(1,18):
    OUT['w%d'%_w]=(lambda w: lambda: place_(w))(_w); OUT['b%d'%_w]=(lambda w: lambda: boss_(w))(_w)
def one(n): OUT[n]().save('assets/manga/%s.png'%n,optimize=True); return n
if __name__=='__main__':
    w=sys.argv[1:] or list(OUT)
    with Pool(5) as p: print(*p.imap_unordered(one,w))
