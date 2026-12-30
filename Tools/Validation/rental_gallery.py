"""Build a portable, offline route review from RentalPlans, AdelaideReview and MenuReview."""
from pathlib import Path
import html
import json
import subprocess
import sys

src, out = map(Path, sys.argv[1:3])
out.mkdir(exist_ok=True,parents=True)
plans = json.loads((src/'plans.json').read_text())
venues = [
    ('Pooraka','Pro Karts Pooraka','Research Road','Outdoor petrol','393 m from a mapped lap. The inside switchbacks, hairpins and grid location need a local reference.',[0,35,148,256]),
    ('Kartmania','Kartmania','Port Wakefield Road · Gepps Cross','Mixed petrol','The operator lists 14 turns. Check which one is banked and where you enter and leave the building. This version uses the dry route only.',[0,76,280,365,468,557]),
    ('Drift','Drift City','Philip Highway · Elizabeth South','Indoor electric','Rejected fictional prototype. Onboard footage shows a right into the climb and a left under the deck. These simulated views disagree with the recorded route.',[0,45,83,151,156])]
north='--north' in sys.argv[3:]
if north:
    venues = [
        ('Holden','OZ EKARTS','Holden Hill','Indoor electric','The operator lists 10 turns on coated concrete. Check the switchbacks and the location of the gradient. Gradient location unknown. The provisional route is flat.',[0,35,79,117,153]),
        ('Championship','Southern · Championship','Waterloo Corner','Outdoor sprint','The two game routes share the grid and return. The branching point and extension are provisional. The club runs both directions.',[0,123,246,400,575,816]),
        ('Classic','Southern · Classic','Waterloo Corner','Outdoor sprint','A historical driving guide describes the left-right opening, the chicane and the run out of the final two turns. Check the sequence against the current short circuit.',[0,111,230,400,603]),
        ('Adult','X Karts · Adult','Evanston South','Outdoor petrol','The adult track has ten turns and is six metres wide. Check the shape and orientation of the two separate circuits. The petrol rental is a class proxy.',[0,56,137,201,294]),
        ('Junior','X Karts · Junior','Evanston South','Outdoor electric','The junior track has eight turns and is six metres wide. The 30 km/h electric limit is a game estimate. Actual controller settings are unknown.',[0,49,107,153])]
mallala='--mallala' in sys.argv[3:]
if mallala:
    venues = [('Mallala','Mallala Kartdrome','Mallala · South Australia','Outdoor petrol',
               'The 790 m lap uses the game’s RT8 for the 390 cc hire class. The orange line shows the estimated position of the 386 m infield link. The pale line follows the 404 m shared return. Check the hairpin, the left through the esses and the final right onto the grid.',
               [0,43,100,256,355,445,591,666,709,752])]
def svg(key, title):
    d=plans[key]
    samples=d['road']
    points=samples+d['service']
    x0,x1=min(p[0] for p in points),max(p[0] for p in points)
    y0,y1=min(p[1] for p in points),max(p[1] for p in points)
    scale=min(876/(x1-x0),418/(y1-y0))
    def xy(p):return (500+(p[0]-(x1+x0)*.5)*scale,270-(p[1]-(y1+y0)*.5)*scale)
    def point(p):return '%.1f,%.1f'%xy(p)
    def line(pts,w,c):return f'<polyline points="{" ".join(map(point,pts))}" fill="none" stroke="{c}" stroke-width="{w:.1f}" stroke-linejoin="round" stroke-linecap="round"/>'
    route=samples+[samples[0]]
    width=d['width']*scale
    body=line(d['service'],3.7*scale,'#a48660')
    for ribbon in [route,[p for p in samples if p[2]>1.8]]:
        if ribbon:
            body+=line(ribbon,width+7,'#11161e')+line(ribbon,width,'#36434f')+line(ribbon,3,'#d7e0e8')
    if key == 'Mallala':
        link = [p for i,p in enumerate(samples) if 42 <= i*d['length']/len(samples) < 428]
        body += line(link,5,'#ff9356')
    for index,s in enumerate(d['turns']):
        u=round(s*len(samples)/d['length'])%len(samples)
        x,y=xy(samples[u])
        body+=f'<g><title>Turn {index+1} · {s:.1f} m</title><circle cx="{x:.1f}" cy="{y:.1f}" r="19" fill="#ddfa40" stroke="#101820" stroke-width="3"/><text x="{x:.1f}" y="{y+7:.1f}" fill="#101820" text-anchor="middle" font-family="Helvetica, sans-serif" font-size="20" font-weight="700">{index+1}</text></g>'
    x,y=xy(samples[0])
    # The grid tangent points to the right in each local design frame.
    body+=f'<path transform="translate({x:.1f} {y:.1f})" d="M-4 -13 V13 M2 0 H24 M15 -8 L25 0 15 8" fill="none" stroke="#65d5f8" stroke-width="6"/>'
    result=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 540" width="1000" height="540" role="img"><title>{title} · estimated game layout</title><rect width="1000" height="540" fill="#11161e"/>{body}</svg>'
    (out/(key+'.svg')).write_text(result)
def asset(path,prefix=""):
    dest=prefix+path.stem+'.jpg'
    subprocess.run(['magick',str(path),'-strip','-quality','91',str(out/dest)],check=True)
    return dest
def tile(path,label):
    return f'<figure><a href="{path}"><img loading="lazy" src="{path}" alt="{html.escape(label)}"></a><figcaption>{html.escape(label)}</figcaption></figure>'
sections=''
for k,title,address,category,desc,views in venues:
    svg(k,title)
    site=k.lower()
    hero=asset(src/'gallery'/(site+'-tv.png'))
    cockpit=''.join(tile(asset(src/'play'/f'{k}-drive-{i}.png'),f'Driver · {metres} m') for i,metres in enumerate(views))
    chase=tile(asset(src/'play'/(k+'-chase.png')),f'Chase · {views[2]} m')
    extras=''
    if len(views)%2:
        cockpit+=chase
    else:
        extras=chase
    for slug,label in [('-grid','Garage'),('-flag','Race finish')]:
        extras+=tile(asset(src/'gallery'/(site+slug+'-tv.png')),label+' · 4K')
    pair=''
    if (north or mallala) and (src/'before'/(k+'-drive-0.png')).exists():
        old=asset(src/'before'/(k+'-drive-0.png'),'first-')
        current=asset(src/'play'/(k+'-drive-0.png'))
        pair=f'<details><summary>Compare the first fit at the grid</summary><div class="pair">{tile(old,"First design")}{tile(current,"Build 81")}</div></details>'
    sections+=f'''<section id="{k}"><div class="eyebrow">{address}</div>
    <h2>{title}</h2><strong>{category}　/　{plans[k]["length"]} m　/　{len(plans[k]["turns"])} model turns</strong><p>{desc}</p>
    <div>{tile(hero,'Circuit selection · 4K')}{tile(k+'.svg','Game turn numbers · Blue arrow at start · Tan service lane')}</div>
    <div>{cockpit}</div><div>{extras}</div>{pair}</section>'''
links=''.join(f'<a href="#{v[0]}">{v[1]}</a>' for v in venues)
page='''<!doctype html><html lang="en-AU"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Adelaide rentals · Apex Kart Lab</title><style>
*{box-sizing:border-box}body{margin:auto;padding:4vw;max-width:1480px;background:#080c11;color:#eaf1f5;font:17px/1.45 system-ui}
h1,h2{margin:.06em 0 .35em;letter-spacing:-.045em;line-height:1.06;font-weight:850}
h1{font-size:clamp(38px,6vw,96px)}h2{font-size:clamp(34px,4vw,68px)}
header,section{padding:28px 0 35px;border-bottom:1px solid #354151}
p{max-width:78ch;color:#c2ced7}.eyebrow{color:#daf445;text-transform:uppercase;font-weight:750;font-size:14px;letter-spacing:.11em}
summary{color:#83dcfb;cursor:pointer}nav,.pair,section>div:not(.eyebrow){display:flex;gap:18px;flex-wrap:wrap}a{color:#83dcfb;text-underline-offset:.24em}
a:focus-visible{outline:3px solid #ddfa40}figure{margin:9px 0;flex:1 1 31%;min-width:255px}img{display:block;width:100%;aspect-ratio:16/9;object-fit:contain;background:#11161e}
figcaption{font-size:14px;margin-top:6px;color:#b8c7d4}strong{font-variant-numeric:tabular-nums}
@media(max-width:640px){figure{flex-basis:100%}nav{gap:12px}}
</style><header><div class="eyebrow">Apex Kart Lab　/　Build 80</div><h1>Adelaide rentals</h1>
<p>Three provisional layouts. The map numbers refer to the game. To flag a difference, name the venue, the nearest turn and what comes next on the real track. The blue arrow marks the game direction. North is unknown.</p>
<p>Captured from the simulator’s software renderer. Select any image to view it at full size.</p><nav>'''+links+'</nav></header>'+sections+'</html>'
if north:
    page=page.replace('Adelaide rentals','Northern Adelaide').replace('Build 80','Build 81').replace('Three provisional layouts.', 'Five provisional practice layouts.')
if mallala:
    page=page.replace('Adelaide rentals','Mallala Kartdrome').replace('Build 80','Build 82').replace('Build 81','Build 82')
    page=page.replace('Three provisional layouts.', 'Provisional clockwise practice layout.').replace('Compare the first fit at the grid','Compare the original and revised surroundings')
    if (out/'Mallala.mp4').exists():
        film = '<video controls playsinline preload="metadata" poster="Mallala-drive-0.jpg" style="width:100%" src="Mallala.mp4"></video>'
        page=page.replace('<nav>'+links+'</nav>',film+'<p><a href="Mallala.mp4">Open the flying lap</a> · Silent cockpit replay at 24 fps. The simulated driver uses the standard game physics.</p>')
(out/'index.html').write_text(page)
