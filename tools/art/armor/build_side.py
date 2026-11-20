import cv2, numpy as np
S='/mnt/user-data/uploads/castle-platformer/assets/characters/'
new=cv2.imread('new_reg.png',cv2.IMREAD_UNCHANGED)
H,W=new.shape[:2]
dd=np.linalg.norm(new[...,:3].astype(np.float32)-np.array([199,199,200],np.float32),axis=2)
pocket=np.zeros((H,W),bool); pocket[930:1010,180:340]=True
new[...,3]=np.where(pocket&(dd<24),0,new[...,3])
disp=[(183,100),(260,92),(330,98),(372,155),(374,250),(362,330),(338,372),(330,400),(333,488),(388,545),(388,565),(332,612),(246,612),(236,530),(203,492),(190,430),(176,330),(178,250)]
poly=np.array([(x/1.2,y/1.2+480) for x,y in disp],np.int32)
m=np.zeros((H,W),np.uint8); cv2.fillPoly(m,[poly],255)
mb=cv2.GaussianBlur(m,(0,0),1.0)
armA=new.copy(); armA[...,3]=np.minimum(new[...,3],mb)
md=cv2.dilate(m,np.ones((9,9),np.uint8))>0
HEM=956
body=new.copy().astype(np.float32)
rng=np.random.RandomState(3)
for y in range(H):
    row=md[y]
    if not row.any(): continue
    if y>=HEM: body[y,row]=0; continue
    xs=np.nonzero(row)[0]; x0,x1=xs.min(),xs.max(); l=x0-1; r=x1+1
    if y>=895:
        src=np.clip(xs+140,0,W-1)
        body[y,xs]=new[y,src]; continue
    cl=new[y,max(l-3,0):l+1].astype(np.float32).mean(0); cr=new[y,r:r+4].astype(np.float32).mean(0)
    if cl[3]<128 or cr[3]<128: body[y,row]=0; continue
    n=x1-x0+1; t=np.linspace(0,1,n)[:,None]
    seg=cl[None,:]*(1-t)+cr[None,:]*t; seg[:,:3]+=rng.normal(0,2.0,(n,3)); seg[:,3]=255
    idx=np.arange(x0,x1+1); sel=row[x0:x1+1]; body[y,idx[sel]]=seg[sel]
bl=cv2.GaussianBlur(body[...,:3],(0,0),sigmaX=3,sigmaY=7)
core=cv2.erode(md.astype(np.uint8),np.ones((11,11),np.uint8))>0
body[...,:3]=np.where(core[...,None],bl,body[...,:3])
body=np.clip(body,0,255).astype(np.uint8)
body[...,3]=np.where(md,body[...,3],new[...,3])
body[962:,:340,3]=0
body[996:,:,3]=0
cv2.imwrite('body_armor.png',body); cv2.imwrite('arm_armor.png',armA)
