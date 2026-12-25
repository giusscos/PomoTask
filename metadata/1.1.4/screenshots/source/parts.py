"""Cuts app components out of the iPhone captures: python3 parts.py"""
import json,os
from PIL import Image,ImageDraw
R='../raw/iphone/'; os.makedirs('in',exist_ok=True); J={}
def cut(n,src,box,r,bg=None,pad=0):
    i=Image.open(R+src+'.png').convert('RGB').crop(box)
    if pad:
        o=Image.new('RGB',(i.width+2*pad,i.height+2*pad),bg); o.paste(i,(pad,pad)); i=o; box=(box[0]-pad,box[1]-pad,box[2]+pad,box[3]+pad)
    m=Image.new('L',(i.width*3,i.height*3),0); ImageDraw.Draw(m).rounded_rectangle((3,3,i.width*3-4,i.height*3-4),r*3,fill=255); i.putalpha(m.resize(i.size,Image.LANCZOS)); i.save(f'in/{n}.png')
    J[n]=dict(x=box[0]/1320,y=box[1]/2868,w=(box[2]-box[0])/1320,h=(box[3]-box[1])/2868)
cut('dial','timer',(20,840,1300,1500),110)
cut('today','timer',(300,2290,1020,2560),90)
cut('checkin','checkin',(24,1700,1296,2680),110)
cut('flow','checkin',(84,1898,1236,2108),72); cut('much','checkin',(84,2148,1236,2356),72); cut('break','checkin',(84,2396,1236,2604),72)
cut('struggle','struggle',(24,1700,1296,2740),110)
cut('ask','plan',(60,607,1260,828),70); cut('plan','plan',(62,894,1258,1554),84)
cut('rows','classic',(50,520,1270,1256),70,(255,255,255),36)
cut('pattern','stats',(50,745,1268,1268),66); cut('calendar','stats',(50,1337,1268,2396),66)
json.dump(J,open('in/parts.json','w'))
