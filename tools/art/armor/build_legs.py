import cv2, numpy as np
S='/mnt/user-data/uploads/castle-platformer/assets/characters/'
def clean(l):
    o=l.copy(); B,G,R=[o[...,i].astype(int) for i in range(3)]
    bad=((R>B+26)|(R>G+26))&(o[...,3]>10)
    bad[1012:]=False
    bad=cv2.dilate(bad.astype(np.uint8),np.ones((5,5),np.uint8))>0
    bad&=(o[...,3]>10)
    o[bad,3]=0
    return o
def fill_down(o,top,base_src):
    for y in range(top,base_src):
        ys=base_src+(base_src-y); srow=o[ys]; xs=np.nonzero(srow[:,3]>200)[0]
        if not len(xs): continue
        for x in range(xs.min(),xs.max()+1):
            if o[y,x,3]<30: o[y,x]=srow[x]
    return o
ln=cv2.imread(S+'parts/arnold_leg_near.png',cv2.IMREAD_UNCHANGED)
lf=cv2.imread(S+'parts/arnold_leg_far.png',cv2.IMREAD_UNCHANGED)
out=[]
for l in (ln,lf):
    o=clean(l); o[:945,:,3]=0
    o=fill_down(o,940,1004)
    o=fill_down(o,900,1004) if False else o
    # extend upward by mirroring around y=1000
    for y in range(900,940):
        ys=1000+(1000-y); srow=o[ys]; xs=np.nonzero(srow[:,3]>200)[0]
        if not len(xs): continue
        for x in range(xs.min(),xs.max()+1):
            if o[y,x,3]<30: o[y,x]=srow[x]
    out.append(o)
cv2.imwrite('leg_near_armor.png',out[0]); cv2.imwrite('leg_far_armor.png',out[1])
