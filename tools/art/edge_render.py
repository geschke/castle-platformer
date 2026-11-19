"""Preview of the tile edge look (irregular outline, rim light, shadow) on a test scene.

The Godot tile builder (tools/build_tiles.gd) has to reproduce this look per 32 px tile.
"""
import cv2, numpy as np
arn=None  # optional player sprite (BGRA), set by preview_edges.py

def tile_to(tex,w,h):
    th,tw=tex.shape[:2]
    return np.tile(tex,(h//th+1,w//tw+1,1))[:h,:w]

def noise_field(H,W,rng):
    f=np.zeros((H,W),np.float32)
    for sig,wt in ((5.0,1.0),(2.2,0.45)):
        n=cv2.GaussianBlur(rng.normal(0,1,(H,W)).astype(np.float32),(0,0),sig)
        n/=n.std()+1e-6
        f+=wt*n
    f=(f-f.min())/(f.max()-f.min())
    return f

def render(stone,name,seed=3,amp=5.5,amp_top=3.0,base=0.8,bgcol=(44,40,38)):
    rng=np.random.default_rng(seed)
    W,H=1280,720; T=32
    mask=np.zeros((H,W),np.uint8)
    def block(x0,y0,x1,y1): mask[y0*T:y1*T,x0*T:x1*T]=1
    block(0,19,40,23); block(0,0,1,19); block(14,14,22,15); block(28,10,36,11); block(30,15,40,19)
    # background: dark warm vertical gradient
    bg=np.zeros((H,W,3),np.float32)
    g=np.linspace(1.15,0.8,H)[:,None,None]
    bg[:]=np.array(bgcol,np.float32)*g
    # irregular outline: directional distances, so the top edge can be calmer than the sides
    def run(m,axis,rev):
        a=m if axis==1 else m.T
        if rev: a=a[:,::-1]
        out=np.zeros(a.shape,np.float32); cur=np.zeros(a.shape[0],np.float32)
        for i in range(a.shape[1]):
            cur=np.where(a[:,i]>0,cur+1,0); out[:,i]=cur
        if rev: out=out[:,::-1]
        return out if axis==1 else out.T
    mm=mask.copy()
    dl=run(mm,1,False); dr=run(mm,1,True); dup=run(mm,0,False); ddn=run(mm,0,True)
    n=noise_field(H,W,rng)
    thr_top=base+amp_top*(n**1.3)
    thr_side=base+amp*(n**1.3)
    side=np.minimum(np.minimum(dl,dr),ddn)
    m2=np.minimum(np.clip((side-thr_side)/1.0+0.5,0,1),np.clip((dup-thr_top)/1.0+0.5,0,1))*(mask>0)
    dist=np.minimum(np.minimum(dl,dr),np.minimum(dup,ddn))
    st=tile_to(stone,W,H).astype(np.float32)
    # shadow behind
    sh=cv2.GaussianBlur(m2,(0,0),8); sh=np.roll(sh,(8,5),(0,1))
    img=bg*(1-0.5*sh[...,None])
    # shading from the outline: light from top-left
    hs=cv2.GaussianBlur(m2,(0,0),1.1)
    gx=cv2.Sobel(hs,cv2.CV_32F,1,0,ksize=3); gy=cv2.Sobel(hs,cv2.CV_32F,0,1,ksize=3)
    light=np.clip((gx*0.5+gy*1.0),-1,1)
    col=st*(1+0.30*light[...,None])
    col+= 12*np.clip(light,0,1)[...,None]
    # inner ambient occlusion band + dark joint at the very edge
    inner=np.clip(1-dist/5.0,0,1)
    edge_dark=np.clip(1-np.abs(m2-0.5)*2.2,0,1)
    col*= (1-0.22*inner[...,None])
    col*= (1-0.55*edge_dark[...,None])
    out=img*(1-m2[...,None])+col*m2[...,None]
    out=np.clip(out,0,255).astype(np.uint8)
    def paste(ax,ay):
        a=arn; al=a[...,3:4].astype(np.float32)/255
        reg=out[ay:ay+a.shape[0],ax:ax+a.shape[1]].astype(np.float32)
        out[ay:ay+a.shape[0],ax:ax+a.shape[1]]=(reg*(1-al)+a[...,:3]*al).astype(np.uint8)
    if arn is not None:
      paste(620-arn.shape[1]//2,19*T-arn.shape[0]+2)
      paste(18*T-arn.shape[1]//2,14*T-arn.shape[0]+2)
    cv2.imwrite(name,out)
    return out
