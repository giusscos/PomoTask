"""Trims every render in obj/ and saves it as WebP: python3 crop.py"""
import glob,os
from PIL import Image
for f in glob.glob('obj/*.png'):
    i=Image.open(f); i=i.crop(i.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()); i.save(f[:-3]+'webp',quality=92,method=6); os.remove(f); print(f,i.size)
