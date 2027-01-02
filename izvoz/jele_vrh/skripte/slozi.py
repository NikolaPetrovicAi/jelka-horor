# r_<Biom>.png (slike.py) -> UI_Jela_<Biom>.png (isto platno kao ranije) i Jela_<Biom>.png (512, obris)
import sys
from PIL import Image, ImageFilter
R, STARO, O = sys.argv[1:4]
GLOW={'Sever':(60,200,255),'Istok':(255,140,30),'Jug':(130,230,60),'Zapad':(190,95,255)}
def sloj(m,b,j=1.0):
    x=Image.new('RGBA',m.size,b+(0,)); x.putalpha(m.point(lambda v:int(min(255,v*j)))); return x
def debljaj(m,n):
    for _ in range(n): m=m.filter(ImageFilter.MaxFilter(3)) if _%2 else m.filter(ImageFilter.GaussianBlur(1)).point(lambda v:255 if v>50 else 0)
    return m
def stavi(t,W,H,mx,my,dno):
    s=min(mx/t.width,my/t.height); t=t.resize((round(t.width*s),round(t.height*s)),Image.LANCZOS)
    v=Image.new('RGBA',(W,H)); v.paste(t,((W-t.width)//2,H-dno-t.height)); return v
for n,c in GLOW.items():
    if len(sys.argv)>4 and n not in sys.argv[4:]: continue
    t=Image.open(f'{R}/r_{n}.png').convert('RGBA'); t=t.crop(t.getchannel('A').point(lambda v:255 if v>20 else 0).getbbox())
    W,H=Image.open(f'{STARO}/UI_Jela_{n}.png').size
    v=stavi(t,W,H,W-44,H-44,22); Image.alpha_composite(sloj(v.getchannel('A').filter(ImageFilter.GaussianBlur(11)),c,.9),v).save(f'{O}/UI_Jela_{n}.png')
    v=stavi(t,512,512,456,464,24); m=v.getchannel('A').point(lambda q:255 if q>120 else 0)
    r=Image.alpha_composite(sloj(debljaj(m,16).filter(ImageFilter.GaussianBlur(10)),c,.8),sloj(debljaj(m,14).filter(ImageFilter.GaussianBlur(.8)),(10,8,14)))
    r=Image.alpha_composite(r,sloj(debljaj(m,5).filter(ImageFilter.GaussianBlur(.8)),c)); Image.alpha_composite(r,v).save(f'{O}/Jela_{n}.png')
