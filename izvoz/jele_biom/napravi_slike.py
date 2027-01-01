from PIL import Image, ImageFilter
import numpy as np, os
import sys; I=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'; O=I+'jele_biom/'
GLOW={'Sever':(60,200,255),'Istok':(255,140,30),'Jug':(130,230,60),'Zapad':(190,95,255)}
def sloj(maska,boja,jac=1.0):
    x=Image.new('RGBA',maska.size,boja+(0,)); x.putalpha(maska.point(lambda v:int(min(255,v*jac)))); return x
def debljaj(m,n):
    for _ in range(n): m=m.filter(ImageFilter.MaxFilter(3)) if _%2 else m.filter(ImageFilter.GaussianBlur(1)).point(lambda v:255 if v>50 else 0)
    return m
p=Image.new('RGB',(4*420,2*420),(40,42,50))
for k,(n,c) in enumerate(GLOW.items()):
    a=np.array(Image.open(I+f'interfejs/UI_Jela_{n}Seeker.png').convert('RGBA')).astype(float)
    h=np.array(Image.fromarray(a[...,:3].astype('uint8')).convert('HSV'))/255.
    z=(h[...,0]>.09)&(h[...,0]<.18)&(h[...,1]>.45)
    a[...,:3]=np.where(z[...,None],np.array(c)[None,None]*h[...,2:3],a[...,:3])
    a[...,3]=np.clip((a[...,3]-200)*255/55,0,255)   # bez starog sjaja
    H,W=a.shape[:2]; yy,xx=np.mgrid[0:H,0:W]
    a[...,3]=np.where((xx>136)&(xx<{'Zapad':229}.get(n,256))&(yy<215)&(abs(xx-196)>(yy-163)*{'Jug':1.7}.get(n,1.0)),0,a[...,3])  # bez fenjera, vrh u šiljak
    t=Image.fromarray(a.clip(0,255).astype('uint8'),'RGBA'); m=t.getchannel('A')
    print(n,m.getbbox())
    u=Image.alpha_composite(sloj(m.filter(ImageFilter.GaussianBlur(11)),c,.9),t); u.save(O+f'UI_Jela_{n}.png')
    b=m.getbbox(); t2=t.crop(b); s=min(456/t2.width,456/t2.height)
    t2=t2.resize((round(t2.width*s),round(t2.height*s)),Image.LANCZOS)
    v=Image.new('RGBA',(512,512)); v.paste(t2,((512-t2.width)//2,512-24-t2.height))
    m=v.getchannel('A').point(lambda q:255 if q>120 else 0)
    r=Image.alpha_composite(sloj(debljaj(m,16).filter(ImageFilter.GaussianBlur(10)),c,.8),sloj(debljaj(m,14).filter(ImageFilter.GaussianBlur(.8)),(10,8,14)))
    r=Image.alpha_composite(r,sloj(debljaj(m,5).filter(ImageFilter.GaussianBlur(.8)),c)); r=Image.alpha_composite(r,v); r.save(O+f'Jela_{n}.png')
    for q,x in enumerate((u,r)):
        x=x.copy(); x.thumbnail((420,420)); p.paste(x,(k*420+(420-x.width)//2,q*420),x)
