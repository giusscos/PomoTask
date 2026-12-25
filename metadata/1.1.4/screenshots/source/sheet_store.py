"""Contact sheet: python3 sheet_store.py device out.png lang,lang [thumb width]"""
import sys,glob
from PIL import Image
d,o,ls=sys.argv[1:4]; w=int((sys.argv+['240'])[4]); R=[[Image.open(f) for f in sorted(glob.glob(f'../app-store/{d}/{l}/*.jpg'))] for l in ls.split(',')]
h=w*R[0][0].height//R[0][0].width; S=Image.new('RGB',(6*(w+8),len(R)*(h+8)),'#888')
for y,r in enumerate(R):
    for x,i in enumerate(r): S.paste(i.convert('RGB').resize((w,h),Image.LANCZOS),(x*(w+8),y*(h+8)))
S.save(o)
