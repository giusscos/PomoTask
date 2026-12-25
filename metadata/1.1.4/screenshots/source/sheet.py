"""Overview of all looks: python3 sheet.py OUT.png LOOK=Title ... [width=330]"""
import sys,glob
from PIL import Image,ImageDraw,ImageFont
w=next((int(a[6:]) for a in sys.argv if a.startswith('width=')),330); h=w*2868//1320; g=max(10,w//24); t=w//4
R=[a.split('=') for a in sys.argv[2:] if not a.startswith('width=')]
F=ImageFont.truetype('/System/Library/Fonts/SFNSRounded.ttf',int(t*.55))
try: F.set_variation_by_axes([800])
except Exception: pass
o=Image.new('RGB',(6*(w+g)+g,len(R)*(h+t+g)+g),'white'); d=ImageDraw.Draw(o)
for y,(a,n) in enumerate(R):
    Y=g+y*(h+t+g); d.text((g,Y+t*.12),f'{y+1}  {n}',font=F,fill='#17171B')
    for x,f in enumerate(sorted(glob.glob(f'../looks/{a}/en/*.jpg'))):
        m=Image.new('L',(w,h),0); ImageDraw.Draw(m).rounded_rectangle((0,0,w-1,h-1),w//14,fill=255); o.paste(Image.open(f).resize((w,h),Image.LANCZOS),(g+x*(w+g),Y+t),m)
o.save(sys.argv[1])
