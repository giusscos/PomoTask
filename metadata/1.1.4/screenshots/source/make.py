"""App Store proposals, iPhone: python3 make.py LOOK[,LOOK] [languages] [screens] -> ../looks/<look>/<language>/NN-<screen>.jpg"""
import sys,os,subprocess,html,json,time
from copy_ import T
from flat import D as FLAT
D=os.path.abspath('.'); CAP=os.path.abspath('../raw/iphone'); PJ=json.load(open('in/parts.json'))
S=['timer','checkin','plan','struggle','classic','stats']; W,H=1320,2868
INK,IV='#17171B','#F6EFE3'
def img(src,x,y,w,r=0,z=2,sh='.30',extra=''): return f'<img src="file://{src}" style="position:absolute;left:{x*W}px;top:{y*H}px;width:{w*W}px;z-index:{z};transform:translate(-50%,-50%) rotate({r}deg);filter:drop-shadow(0 26px 34px rgba(0,0,0,{sh}));{extra}">'
def obj(n,x,y,w,r=0,z=2,sh='.30',extra=''): return img(f'{D}/obj/{n}.webp',x,y,w,r,z,sh,extra)
def part(n,x,y,w,r=0,z=6,sh='.34'): return img(f'{D}/in/{n}.png',x,y,w,r,z,sh)
def phone(s,w,top,r=0,dim=0,cls='dv'):
    dw=w*W; bz=dw*.024; sw=dw-2*bz
    return f'<div class={cls} style="left:{(W-dw)/2}px;top:{top*H}px;width:{dw}px;height:{sw*H/W+2*bz}px;border-radius:{dw*.15}px;padding:{bz}px;transform:rotate({r}deg)"><div class=sc style="border-radius:{dw*.126}px"><img src="file://{CAP}/{s}.png"><div class=isl style="width:{dw*.236}px;height:{dw*.0885}px;top:{dw*.036}px"></div>{f"<div style=position:absolute;inset:0;background:rgba(0,0,0,{dim})></div>" if dim else ""}</div></div>'
def pop(n,w,top,scale,dy=0,r=0):
    p=PJ[n]; dw=w*W; bz=dw*.024; sw=dw-2*bz; y=top*H+bz+(p['y']+p['h']/2)*sw*H/W
    return part(n,.5,y/H+dy,scale,r)
def sheet(s,y,r=0):
    # the check-in cards sit too low on a cropped phone, so they float in front of it
    return part(s,.5,y,.86,r,7,'.42') if s in('checkin','struggle') else ''
def under(s,top,r=0,cls='dv'): return phone('timer',.80,top,r,.28,cls) if s in('checkin','struggle') else phone(s,.80,top,r,0,cls)
def tilt(k): return (-4,4)[k%2]
def objects(s,k):
    bg={'timer':('#FFC93A','#FFAE12',INK),'checkin':('#2B2C35','#121318','#fff'),'plan':('#7CC7FA','#3F9DEB',INK),'struggle':('#14805B','#08513A','#fff'),'classic':('#FFD9CF','#F9AF9C',INK),'stats':('#3A41B8','#1B1F6B','#fff')}[s]
    o={'timer':('timer',.5,.332,.55,0),'checkin':('flame',.5,.365,.42,5),'plan':('bubble',.5,.365,.60,-3),'struggle':('mug',.53,.355,.44,0),'classic':('clock',.5,.36,.44,-5),'stats':('trio',.5,.372,.86,0)}[s]
    return bg,obj(*o)+under(s,.45,tilt(k))+sheet(s,.825,tilt(k)),dict(fs=.115)
def simple(s,k):
    bg={'timer':IV,'checkin':'#DC2424','plan':INK,'struggle':'#FFC93A','classic':'#DC2424','stats':IV}[s]
    return (bg,bg,INK if bg in(IV,'#FFC93A') else '#fff'),phone(s,.835,.243),dict(fs=.125)
def parts(s,k):
    bg={'timer':'#FFC93A','checkin':'#23242B','plan':'#7CC7FA','struggle':'#0F6B4A','classic':'#DC2424','stats':'#23287F'}[s]; w,t=.76,.262
    o={'timer':[('dial',.96),('today',.66)],'checkin':[('checkin',.97)],'plan':[('ask',.90),('plan',.97)],'struggle':[('struggle',.97)],'classic':[('rows',.97)],'stats':[('pattern',.94),('calendar',.94)]}[s]
    dy={'plan':.018,'ask':-.026,'checkin':-.045,'struggle':-.045,'today':-.02,'pattern':-.04,'calendar':.03,'rows':.03}
    return (bg,bg,INK if s in('timer','plan') else '#fff'),phone(s,w,t,0,.18)+''.join(pop(n,w,t,q,dy.get(n,0)) for n,q in o),dict(fs=.125)
def flat(s,k):
    bg={'timer':'#FFC93A','checkin':IV,'plan':'#7CC7FA','struggle':'#E22B26','classic':'#BFE3C0','stats':'#F7A8B8'}[s]
    w,y={'timer':(.92,.330),'checkin':(.50,.355),'plan':(.66,.350),'struggle':(.52,.352),'classic':(.54,.352),'stats':(.56,.352)}[s]
    return (bg,bg,'#fff' if s=='struggle' else INK),f'<div style="position:absolute;z-index:2;left:{W/2}px;top:{y*H}px;width:{w*W}px;transform:translate(-50%,-50%)">{FLAT[s]}</div>'+under(s,.455,0,'fv')+sheet(s,.825),dict(fs=.118)
def cinema(s,k):
    # one row of growing blocks runs through the whole set
    n=6*3; c=''
    for i in range(-1,n+2):
        x=((i+.5)/3-k)*W; r=44+max(i,0)*4.2; y=(.40-.004*i)*H
        c+=f'<circle cx="{x}" cy="{y}" r="{r}" fill="{"#FF3B30" if i%3!=2 else "none"}" stroke="#FF6A5E" stroke-width="{0 if i%3!=2 else 7}" stroke-dasharray="22 16"/><text x="{x}" y="{y+r*.27}" font-size="{r*.78}" text-anchor="middle" fill="#fff" font-weight="800" font-family="ui-rounded">{5+max(i,0)*2+max(i,0)//3}</text>'
    row=f'<svg width={W} height={H} style="position:absolute;left:0;top:0;z-index:3;filter:drop-shadow(0 0 46px rgba(255,59,48,.75))">{c}</svg>'
    o={'timer':obj('timer',.5,.70,1.18,0,2,'.0'),
       'checkin':part('flow',.5,.535,.93)+part('much',.5,.64,.93)+part('break',.5,.745,.93),
       'plan':part('ask',.5,.500,.93)+part('plan',.5,.675,.93),
       'struggle':part('struggle',.5,.665,.93),
       'classic':part('rows',.5,.645,.93),
       'stats':part('pattern',.5,.512,.93)+part('calendar',.5,.795,.93)}[s]
    if s=='checkin': o=obj('timer',-.5,.70,1.18,0,2,'.0')+o
    return ('#33343D','#0A0B0E','#fff'),row+o,dict(fs=.125)
def harvest(s,k):
    f,c1,c2,ink,w,r,y={'timer':('tomato','#FFE3D6','#FFC2AB',INK,.62,-6,.385),'checkin':('lemon','#4F8DF5','#1F56C9','#fff',.60,4,.380),'plan':('carrot','#2F9E63','#0E6B3E','#fff',.40,14,.360),'struggle':('eggplant','#FFC93A','#FFAE12',INK,.50,6,.372),'classic':('trio','#9ED8FF','#5DB6F2',INK,.90,0,.385),'stats':('lemon','#8F1D3F','#5E0F29','#fff',.60,-24,.380)}[s]
    o=obj(f,.5,y,w,r)
    if s=='stats': o=obj('carrot',.20,.375,.27,-22,1)+obj('eggplant',.79,.37,.32,16,1)+obj('tomato',.49,.385,.46,4,2)
    return (c1,c2,ink),o+under(s,.465)+sheet(s,.83),dict(fs=.115)
def numbers(s,k):
    t,bg,ink,n,fs={'timer':('45′','#FFC93A',INK,'#fff',.62),'checkin':('−3′','#1F56C9','#fff','#8FB6FF',.66),'plan':('2 h',INK,'#fff','#DC2424',.66),'struggle':('−⅓','#14805B','#fff','#7BE0AF',.60),'classic':('25/5',IV,INK,'#DC2424',.42),'stats':('8 h','#8F1D3F','#fff','#FF8FA8',.66)}[s]
    big=f'<div style="position:absolute;z-index:2;left:0;width:{W}px;top:{.365*H-fs*W*.5}px;text-align:center;font:900 {fs*W}px/1 ui-rounded;letter-spacing:-.05em;color:{n};white-space:nowrap">{t}</div>'
    c={'timer':part('dial',.5,.72,.93)+part('today',.5,.885,.62),'checkin':part('flow',.5,.61,.93)+part('much',.5,.715,.93)+part('break',.5,.82,.93),'plan':part('ask',.5,.585,.93)+part('plan',.5,.76,.93),'struggle':part('struggle',.5,.74,.93),'classic':part('rows',.5,.72,.93),'stats':part('calendar',.5,.75,.93)}[s]
    return (bg,bg,ink),big+c,dict(fs=.118)
LOOK=dict(objects=objects,simple=simple,parts=parts,flat=flat,cinema=cinema,harvest=harvest,numbers=numbers)
def page(look,s,lang):
    k=S.index(s); (c1,c2,ink),body,o=LOOK[look](s,k); h,p=T[lang][s]; fs=o['fs']*W; tw=W*.91
    return f'''<!doctype html><meta charset=utf-8><style>html{{zoom:.5}}*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;overflow:hidden;position:relative;background:radial-gradient(120% 70% at 50% 36%,{c1},{c2});color:{ink};font-family:ui-rounded,-apple-system,sans-serif}}
.t{{position:absolute;z-index:8;top:{.05*H}px;left:{(W-tw)/2}px;width:{tw}px;text-align:center}}h1{{font-size:{fs}px;line-height:1.02;font-weight:900;letter-spacing:-.028em;white-space:pre;display:inline-block}}p{{font-size:{.043*W}px;line-height:1.28;font-weight:600;margin-top:{fs*.2}px;opacity:.92;text-wrap:balance}}
.dv,.fv{{position:absolute;z-index:4;background:#050607}}.dv{{box-shadow:0 0 0 7px #3b3f45,0 0 0 10px #8d939b,0 40px 80px rgba(0,0,0,.36)}}.sc{{height:100%;overflow:hidden;position:relative;background:#fff}}.sc img{{width:100%;display:block}}.isl{{position:absolute;left:50%;transform:translateX(-50%);background:#000;border-radius:999px}}
</style><body>{body}<div class=t><h1>{html.escape(h)}</h1><p>{html.escape(p)}</p></div>
<script>document.fonts.ready.then(()=>{{const h=document.querySelector('h1');if(h.scrollWidth>{tw})h.style.fontSize=(parseFloat(getComputedStyle(h).fontSize)*{tw}/h.scrollWidth*.995)+'px'}})</script>'''
if __name__=='__main__':
    looks=list(LOOK) if sys.argv[1]=='all' else sys.argv[1].split(','); langs=sys.argv[2].split(',') if len(sys.argv)>2 else ['en']; want=sys.argv[3].split(',') if len(sys.argv)>3 else S
    os.makedirs('html',exist_ok=True); L=[]; since=time.time()-1
    for a in looks:
        for l in langs:
            for s in want:
                f=f'{D}/html/{a}-{l}-{s}.html'; open(f,'w').write(page(a,s,l)); o=os.path.abspath(f'../looks/{a}/{l}')+f'/{S.index(s)+1:02}-{s}.jpg'; os.makedirs(os.path.dirname(o),exist_ok=True); L.append((f,o))
    Q=[]
    for i in range(min(4,len(L))): j=f'jobs-{os.getpid()}-{i}.txt'; open(j,'w').write('\n'.join(f'{f}\t{o}\t{W}\t{H}' for f,o in L[i::4])); Q.append((j,subprocess.Popen(['./snap',j],stdout=subprocess.DEVNULL)))
    for j,q in Q: q.wait(300); os.remove(j)
    print(len(L),'images, missing:',[o for _,o in L if not os.path.exists(o) or os.path.getmtime(o)<since])
