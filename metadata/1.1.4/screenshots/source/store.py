"""Final App Store images in the app's own look: python3 store.py [languages] [devices] [screens] -> ../app-store/<device>/<language>/NN-<screen>.jpg"""
import sys,os,subprocess,html,time
from PIL import Image
from copy_ import T,ALL,S
D=os.path.abspath('.'); RAW=os.path.abspath('../raw'); R='#DC2424'
STEM=D+'/stem.png'
# W, H = the sizes App Store Connect already holds for this app; the rest are fractions of the width (top, tt: of the height)
DEV={'iphone':dict(W=1242,H=2688,w=.740,top=.318,fs=.125,ss=.043,tt=.094,stem=.62,cut=.36,ry=.262,ru=.050,rad=.150,bz=.024,cap='iphone'),
 'ipad':dict(W=2064,H=2752,w=.675,top=.338,fs=.088,ss=.033,tt=.088,stem=.44,cut=.36,ry=.283,ru=.034,rad=.036,bz=.018,cap='ipad'),
 'iphone-duo':dict(W=2853,H=2007,w=.610,top=.430,fs=.058,ss=.0225,tt=.098,stem=.25,cut=.36,ry=.357,ru=.022,rad=.050,bz=.012,cap='duo')}
def ruler(s,W,y,u):
    """The app's dial, fading at the sides, 10 minutes further on every image."""
    n=S.index(s); mid=5+10*n; px=W/10; o=''
    for m in range(mid-6,mid+7):
        x=W/2+(m-mid)*px; big=m%5==0
        if m<0: continue
        o+=f'<i style="left:{x-(u*.05 if big else u*.03)}px;top:{y}px;width:{u*.1 if big else u*.06}px;height:{u if big else u*.5}px;opacity:{1 if big else .5}"></i>'
        if big: o+=f'<b style="left:{x-u*2}px;top:{y+u*1.12}px;width:{u*4}px;font-size:{u*.52}px">{m}</b>'
    return f'<div class=ru>{o}</div>'+f'<svg style="left:{W/2-u*.22}px;top:{y-u*.52}px" width="{u*.44}" height="{u*.36}" viewBox="0 0 44 36"><path d="M5 4h34L22 32z" fill="#fff" stroke="#fff" stroke-width="6" stroke-linejoin="round"/></svg>'
def page(s,l,dev):
    c=DEV[dev]; W,H=c['W'],c['H']; h,p=T[l][s]; tw=W*.90; fs=c['fs']*W
    cap=f'{RAW}/{c["cap"]}/{s}.png'; iw,ih=Image.open(cap).size; dw=c['w']*W; bz=dw*c['bz']; sw=dw-2*bz
    isl=f'<div class=isl style="width:{dw*.236}px;height:{dw*.0885}px;top:{dw*.036}px"></div>' if dev=='iphone' else ''
    st=c['stem']*W
    return f'''<!doctype html><html lang="{l}"><meta charset=utf-8><style>html{{zoom:.5}}*{{margin:0;box-sizing:border-box}}body{{width:{W}px;height:{H}px;overflow:hidden;position:relative;background:{R};color:#fff;font-family:ui-rounded,-apple-system,sans-serif}}
i,b,svg,.st,.ru{{position:absolute}}.ru{{inset:0;-webkit-mask:linear-gradient(90deg,transparent 7%,#000 32%,#000 68%,transparent 93%)}}i{{background:#fff;border-radius:99px}}b{{text-align:center;font-weight:700;opacity:.9}}
.t{{position:absolute;z-index:8;top:{c["tt"]*H}px;left:{(W-tw)/2}px;width:{tw}px;text-align:center}}h1{{font-size:{fs}px;line-height:1.04;font-weight:900;letter-spacing:{"0" if l in("ja","ko","zh-Hans","zh-Hant") else "-.028em"};white-space:pre;display:inline-block}}p{{font-size:{c["ss"]*W}px;line-height:1.25;font-weight:600;margin-top:{fs*.16}px;opacity:.92;white-space:nowrap;display:inline-block}}
.dv{{position:absolute;background:#050607;box-shadow:0 0 0 {W*.005}px #3b3f45,0 0 0 {W*.0075}px #a9aeb5,0 {W*.03}px {W*.07}px rgba(70,0,0,.45)}}.sc{{height:100%;overflow:hidden;position:relative;background:#fff}}.sc img{{width:100%;display:block}}.isl{{position:absolute;left:50%;transform:translateX(-50%);background:#000;border-radius:999px}}
</style><body><img class=st src="file://{STEM}" style="width:{st}px;left:{(W-st)/2}px;top:{-st*c["cut"]}px">
{ruler(s,W,c["ry"]*H,c["ru"]*W)}<div class=dv style="left:{(W-dw)/2}px;top:{c["top"]*H}px;width:{dw}px;height:{sw*ih/iw+2*bz}px;border-radius:{dw*c["rad"]}px;padding:{bz}px"><div class=sc style="border-radius:{dw*(c["rad"]-c["bz"])}px"><img src="file://{cap}">{isl}</div></div>
<div class=t><h1>{html.escape(h)}</h1><br><p>{html.escape(p)}</p></div>
<script>document.fonts.ready.then(()=>document.querySelectorAll('h1,p').forEach(e=>{{if(e.scrollWidth>{tw})e.style.fontSize=(parseFloat(getComputedStyle(e).fontSize)*{tw}/e.scrollWidth*.99)+'px'}}))</script>'''
if __name__=='__main__':
    a=sys.argv[1:]+['']*3; langs=a[0].split(',') if a[0] not in('','all') else ALL; devs=a[1].split(',') if a[1] else list(DEV); want=a[2].split(',') if a[2] else S
    os.makedirs('html',exist_ok=True); J=[]; since=time.time()-1
    for d in devs:
        for l in langs:
            for s in want:
                f=f'{D}/html/store-{d}-{l}-{s}.html'; open(f,'w').write(page(s,l,d)); o=os.path.abspath(f'../app-store/{d}/{l}/{S.index(s)+1:02}-{s}.jpg'); os.makedirs(os.path.dirname(o),exist_ok=True); J.append((f,o,DEV[d]['W'],DEV[d]['H']))
    Q=[]
    for i in range(min(2,len(J))): j=f'jobs-{os.getpid()}-{i}.txt'; open(j,'w').write('\n'.join(f'{f}\t{o}\t{w+w%2}\t{h+h%2}' for f,o,w,h in J[i::2])); Q.append((j,subprocess.Popen(['./snap',j],stdout=subprocess.DEVNULL)))
    for j,q in Q: q.wait(600); os.remove(j)
    bad=[]
    for _,o,w,h in J:
        if not os.path.exists(o) or os.path.getmtime(o)<since: bad.append(o); continue
        i=Image.open(o)
        if i.size!=(w,h): i.crop((0,0,w,h)).save(o,quality=95,subsampling=0)
        if Image.open(o).size!=(w,h): bad.append((o,i.size))
    print(len(J),'images; problems:',bad)
