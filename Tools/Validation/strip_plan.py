"""Compare the legacy corner rule and actual snapped mesh edges in site metres."""
import csv
import math
from pathlib import Path

folder = Path(__file__).resolve().parents[2] / 'Validation/Circuits'
def read(name):
    with (folder / (name+'.csv')).open() as f:
        return list(csv.DictReader(f))

old, new = [[{k:float(v) for k,v in row.items()} for row in read('robinson-'+b)]
            for b in ('Before','After')]
marks=read('observations')
if len(old)!=len(new) or any(a[k]!=b[k] for a,b in zip(old,new) for k in ('x','y','width','station')):
    raise ValueError('Road changed. Register by position before comparing edges.')
svg=['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 970" width="1280" height="970">',
     '<rect width="1280" height="970" fill="#14232c"/>',
     '<g font-family="Helvetica Neue,Helvetica,sans-serif" fill="#edf6fa">']
def label(x,y,s,size=17,color='#edf6fa'):
    svg.append(f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}">{s}</text>')
def line(points,colour,w,dash='none'):
    path = ' '.join(f'{x:.2f},{y:.2f}' for x,y in points)
    svg.append(f'<polyline points="{path}" stroke="{colour}" stroke-width="{w}" stroke-dasharray="{dash}" fill="none"/>')
def dot(p,r,colour):
    svg.append(f'<circle cx="{p[0]:.2f}" cy="{p[1]:.2f}" r="{r}" fill="{colour}"/>')
def edge(a,d):
    return a['x']-a['forward_y']*d,a['y']+a['forward_x']*d
def loop(rows):
    return zip(rows,rows[1:]+rows[:1])
lo=[min(a[k] for a in new)-6 for k in ('x','y')]
hi=[max(a[k] for a in new)+6 for k in ('x','y')]
scale=min(1170/(hi[0]-lo[0]),640/(hi[1]-lo[1]))
def screen(p):
    return 640+scale*(p[0]-(hi[0]+lo[0])/2),435-scale*(p[1]-(hi[1]+lo[1])/2)
label(50,46,'Robinson Park    /    Nuriootpa',31)
label(940,43,'502 m    ·    ANTICLOCKWISE',19)
teal,amber,white='#59ebcd','#faab69','#ffffff'
for x,s,c in [(52,'Former rule · offset for clarity',amber),(383,'Mapped edge',teal),(590,'Aerial endpoints',white),(827,'Regional ground estimate', '#9eb9ff')]:
    dot((x,83),5,c)
    label(x+15,89,s)
for a,b in loop(new):
    poly=[screen(edge(r,d*r['width']/2)) for r,d in [(a,1),(b,1),(b,-1),(a,-1)]]
    svg.append('<polygon fill="#344955" stroke="#344955" points="'+' '.join(f'{x:.2f},{y:.2f}' for x,y in poly)+'"/>')
line([screen(edge(a,0)) for a in new+[new[0]]],'#95a4ac',1,'5 7')
for side,key in ((1,'left'),(-1,'right')):
    for group,c,extra in [(old,amber,1.3),(new,teal,0)]:
        for a,b in loop(group):
            if a[key]:
                line([screen(edge(r,side*(r['width']/2+extra))) for r in (a,b)],c,3 if extra else 5)
events=[]
for side,key in ((1,'left'),(-1,'right')):
    for a,b in loop(new):
        if a[key]!=b[key]:
            events.append(('entry' if b[key] else 'exit',key,b['station'],edge(b,side*b['width']/2)))
if len(events)!=len(marks): raise ValueError('Missing segment')
with (folder/'fit.csv').open('w') as out:
    w=csv.writer(out,lineterminator='\n')
    w.writerow(['run','end','side','station_m','residual_m'])
    for m in marks:
        p=float(m['x_m']),float(m['y_m'])
        hit=min((e for e in events if e[0]==m['end']),key=lambda e:math.dist(e[3],p))
        events.remove(hit)
        error=math.dist(p,hit[3])
        if error>2: raise ValueError((m,hit,error))
        line([screen(p),screen(hit[3])],white,1.2)
        dot(screen(p),3.3,white)
        w.writerow([m['run'],hit[0],hit[1],hit[2],round(error,3)])
x,y=screen((0,0))
line([(x,y-24),(x,y+24)],white,3)
label(x+10,y+6,'Start  →',16)
line([(70,184),(70+20*scale,184)],white,3)
label(70,171,'20 m')
label(50,809,'Relative height · m',19)
for z in (-1,0,1,2):
    h=885-22*z
    label(53,h+4,str(z),13)
    line([(80,h),(1210,h)],'#354854',1)
line([(80+a['station']/502*1130,885-22*a['height']) for a in new],'#9eb9ff',2.5)
for s in (0,100,200,300,400,502):
    label(80+s/502*1130-7,930,f'{s} m',14)
label(80,955,'Plan in local metres. Traced bands enlarged for review. Elevation is too coarse to resolve surface undulations.',15,'#bad1da')
svg.append('</g></svg>')
(folder/'robinson.svg').write_text('\n'.join(svg)+'\n')
