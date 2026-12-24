# compositor: cut-out character photo (magenta) + inked background + manga effects -> panel art
import numpy as np,sys,math,random
from PIL import Image,ImageFilter,ImageDraw
from ink import ink,tone
W,H=1024,597
def load(n):
    im=Image.open('assets/manga/photos/%s.jpg'%n).convert('RGB'); return im
def cut(n,zoom=1,at=(.5,.5),box=(W,H),flip=False,**k):
    """returns (ink L image, mask L) on a canvas; zoom around the subject; at = where the subject centre goes"""
    im=load(n); a=np.asarray(im,float); r,g,b=a[...,0],a[...,1],a[...,2]
    bg=(r>150)&(b>150)&(g<np.minimum(r,b)*k.pop('key',.62)); mask=Image.fromarray(((~bg)*255).astype('uint8'))
    mask=mask.filter(ImageFilter.MedianFilter(3)) if k.pop('fine',False) else mask.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.MinFilter(3))
    white=Image.new('RGB',im.size,(255,255,255)); white.paste(im,(0,0),mask)
    bb=mask.getbbox(); z=zoom*W/im.width
    if flip: white=white.transpose(0); mask=mask.transpose(0); bb=(im.width-bb[2],bb[1],im.width-bb[0],bb[3])
    # ink only the window that lands on the canvas
    x0=(bb[0]+bb[2])/2-at[0]*box[0]/z; y0=(bb[1]+bb[3])/2-at[1]*box[1]/z; win=(x0,y0,x0+box[0]/z,y0+box[1]/z)
    S=2; glow=k.pop('glow',False)
    w2=white.transform((box[0]*S,box[1]*S),Image.EXTENT,win,Image.BICUBIC,fillcolor=(255,255,255)); m2=mask.transform(box,Image.EXTENT,win,Image.BILINEAR,fillcolor=0)
    I=ink(w2,W=box[0],**k)
    if glow:   # the blue eyes burn white inside a black ring
        q=np.asarray(w2.resize(box,Image.BILINEAR),float); e=Image.fromarray(((((q[...,2]>72)&(q[...,2]>q[...,0]*1.9))*255).astype('uint8'))).filter(ImageFilter.MedianFilter(7)); I.paste(0,(0,0),e.filter(ImageFilter.MaxFilter(15))); I.paste(255,(0,0),e)
    return I,m2.filter(ImageFilter.GaussianBlur(1.5)).point(lambda v:255 if v>120 else 0)
def fit(n,high=.94,wide=.94,key=.62):
    """zoom at which the subject of a photo fills `high` of the canvas height (at most `wide` of its width)"""
    im=load(n); a=np.asarray(im,float); r,g,b=a[...,0],a[...,1],a[...,2]; m=~((r>150)&(b>150)&(g<np.minimum(r,b)*key))
    ys=np.where(m.sum(1)>6)[0]; xs=np.where(m.sum(0)>6)[0]
    return min(high*H/(ys[-1]-ys[0]),wide*W/(xs[-1]-xs[0]))*im.width/W
def back(n,zoom=1.0,shift=(0,0),box=(W,H),**k):
    im=Image.open(n+'.jpg').convert('RGB'); s=max(box[0]/im.width,box[1]/im.height)*zoom; k.setdefault('eq',True)
    I=ink(im,W=int(im.width*s),**k); x=(I.width-box[0])//2+int(shift[0]*box[0]); y=(I.height-box[1])//2+int(shift[1]*box[1]); o=Image.new('L',box,255); o.paste(I,(-x,-y)); return o
def flat(v,box=(W,H)): return Image.new('L',box,v)
def screen(level,period=8,angle=45,box=(W,H),grad=None):
    y,x=np.mgrid[0:box[1]*2,0:box[0]*2]; l=np.full((box[1]*2,box[0]*2),float(level))
    if grad=='down': l=level*(y/(box[1]*2))
    if grad=='up': l=level*(1-y/(box[1]*2))
    if grad=='radial': d=np.hypot((x-box[0])/box[0],(y-box[1])/box[1]); l=level*np.clip(d,0,1.2)
    return Image.fromarray(((~tone(l.shape,period*2,angle,l))*255).astype('uint8')).resize(box,Image.LANCZOS)
def focus(c=(.5,.5),n=170,inner=.34,black=True,box=(W,H),seed=1):
    S=2; R=random.Random(seed); im=Image.new('L',(box[0]*S,box[1]*S),255 if black else 0); d=ImageDraw.Draw(im); cx,cy=c[0]*box[0]*S,c[1]*box[1]*S; far=box[0]*S*1.3
    for i in range(n):
        a=R.random()*2*math.pi; w=R.uniform(.004,.022); r=box[1]*S*inner*R.uniform(.85,1.9)
        d.polygon([(cx+math.cos(a)*r*1.3,cy+math.sin(a)*r),(cx+math.cos(a-w)*far,cy+math.sin(a-w)*far),(cx+math.cos(a+w)*far,cy+math.sin(a+w)*far)],fill=0 if black else 255)
    return im.resize(box,Image.LANCZOS)
def speed(n=120,angle=0,black=True,box=(W,H),seed=2,hole=.0):
    S=2; R=random.Random(seed); im=Image.new('L',(box[0]*S,box[1]*S),255 if black else 0); d=ImageDraw.Draw(im); t=math.tan(math.radians(angle))
    for i in range(n):
        y=R.uniform(-.3,1.3)*box[1]*S; 
        if abs(y/(box[1]*S)-.5)<hole*R.uniform(.7,1.2): continue
        x=R.uniform(-.3,.8)*box[0]*S; l=R.uniform(.25,1.1)*box[0]*S; w=R.uniform(1,7)
        d.polygon([(x,y+x*t),(x+l,y+(x+l)*t-w/2),(x+l,y+(x+l)*t+w/2)],fill=0 if black else 255)
    return im.resize(box,Image.LANCZOS)
def mult(a,b): return Image.fromarray(np.minimum(np.asarray(a),np.asarray(b)))
def lighten(a,b): return Image.fromarray(np.maximum(np.asarray(a),np.asarray(b)))
def put(base,c,halo=5,dark=False):
    I,M=c
    if halo: base.paste(0 if dark else 255,(0,0),M.filter(ImageFilter.MaxFilter(halo*2+1)))
    base.paste(I,(0,0),M); return base
def sil(base,c,val=0,halo=0):
    I,M=c
    if halo: base.paste(255-val,(0,0),M.filter(ImageFilter.MaxFilter(halo*2+1)))
    base.paste(val,(0,0),M); return base
def neg(im): return Image.eval(im,lambda v:255-v)
def draw(im,f):
    S=3; b=im.resize((im.width*S,im.height*S),Image.LANCZOS); d=ImageDraw.Draw(b); f(d,S); return b.resize(im.size,Image.LANCZOS)
def star(d,S,x,y,r,n=14,seed=3,fill=255,line=0,w=4,k=.45):
    R=random.Random(seed); p=[]
    for i in range(n*2):
        a=math.pi*i/n; q=r*(R.uniform(.8,1.25) if i%2==0 else k*R.uniform(.8,1.1)); p.append(((x+math.cos(a)*q)*S,(y+math.sin(a)*q)*S))
    d.polygon(p,fill=fill); d.line(p+[p[0]],fill=line,width=w*S,joint='curve')
