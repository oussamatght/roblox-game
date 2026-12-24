# photo -> manga ink: outlines (difference of blurs), solid blacks, two screentones, paper white
import sys,numpy as np
from PIL import Image,ImageFilter
def tone(shape,period,angle,level):
    h,w=shape; y,x=np.mgrid[0:h,0:w].astype(np.float32); a=np.deg2rad(angle); u=(x*np.cos(a)+y*np.sin(a))/period*2*np.pi; v=(-x*np.sin(a)+y*np.cos(a))/period*2*np.pi
    return (np.cos(u)+np.cos(v))/4+.5 < level   # True = ink dot
def ink(src,W=1024,black=.16,mid=.36,light=.6,line=1.6,eq=True,invert=False):
    im=Image.open(src).convert('RGB') if isinstance(src,str) else src
    S=2; H=int(W*im.height/im.width); g=im.resize((W*S,H*S),Image.LANCZOS).convert('L')
    a=np.asarray(g.filter(ImageFilter.GaussianBlur(1.2*S)),np.float32)/255
    fg=a<.97
    if eq and fg.any():
        lo,hi=np.percentile(a[fg],2),np.percentile(a[fg],97); a=np.where(fg,np.clip((a-lo)/max(hi-lo,.05),0,1)*.93,1.)
    b1=np.asarray(g.filter(ImageFilter.GaussianBlur(line*S*.8)),np.float32)/255; b2=np.asarray(g.filter(ImageFilter.GaussianBlur(line*S*2.2)),np.float32)/255
    edge=(b1-b2)/(b2+.08)<-.055
    out=np.ones(a.shape)
    out[tone(a.shape,7*S,45,.62)&(a<mid)]=0; out[tone(a.shape,7*S,45,.3)&(a<light)&(a>=mid)]=0
    out[a<black]=0
    wl=(b1-b2)/(b2+.08)>.16; out[(a<black*1.0)&wl]=1      # white rim lines inside solid black
    out[edge&(a>=black*.6)]=0
    r=Image.fromarray((out*255).astype('uint8')).resize((W,H),Image.LANCZOS)
    return r
if __name__=='__main__':
    for f in sys.argv[1:]: ink(f).save(f.rsplit('.',1)[0]+'_ink.png')
