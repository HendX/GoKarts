"""Render the camera study from the published JSON. No frames or network required."""
import argparse
import csv
import json
import math
from pathlib import Path
from xml.sax.saxutils import escape

FLOOR, DECK, RAMP = '#45e3d5', '#f7de5d', '#d6deed'
INK, PANEL, MUTED, GREY = '#0b1420', '#111f30', '#9badc1', '#33495e'
WHITE = '#f2f7ff'
# Common projection for the plan and interactive cursor, x right and y down.
PLAN = (595, 418, 24)
LAYERS = [(80,100,FLOOR), (0,16,FLOOR), (16,26,RAMP), (70,80,RAMP), (26,70,DECK)]


def text(x,y,label,size=17,col=WHITE,bold=False,spacing=0,anchor='start'):
    return (f'<text x="{x}" y="{y}" font-size="{size}" fill="{col}" text-anchor="{anchor}" '
            f'font-weight="{700 if bold else 400}" letter-spacing="{spacing}">{escape(label)}</text>')


def project(points,frame):
    x,y,scale = frame
    return [(round(x+p[0]*scale,1), round(y+p[1]*scale,1)) for p in points]


def line(path,color,width,extra=''):
    pts = ' '.join(f'{x},{y}' for x,y in path)
    return f'<polyline points="{pts}" fill="none" stroke="{color}" stroke-width="{width}" {extra}/>'


def arrow(points,i,r=1):
    dx,dy = (a-b for a,b in zip(points[i+1],points[i-1]))
    theta = math.degrees(math.atan2(dy,dx))
    x,y = points[i]
    return (f'<path transform="translate({x} {y}) rotate({theta:.1f}) scale({r})" '
            f'd="M-5 -5 L3 0 L-5 5" stroke="{INK}" stroke-width="3.5" fill="none"/>')


def draw(points,frame,level=None):
    p = project(points,frame)
    is_main = level is None
    w = 16 if is_main else 7
    out = []
    if not is_main:
        out.append(line(p,GREY,3))
    for a,b,c in LAYERS:
        if level and c not in (RAMP,level):
            continue
        segment = p[a:b+1]
        if c==RAMP:
            out.append(line(segment,RAMP,w-3,'stroke-linecap="butt" stroke-dasharray="10 4"' if is_main else 'stroke-linecap="butt" stroke-dasharray="4 3"'))
        else:
            if c==DECK and is_main:
                out.append(line(segment,INK,w+10))
            out.append(line(segment,c,w))
    if level!=DECK:
        for i in [5,13,85,95]:
            out.append(arrow(p,i,1 if is_main else .51))
        x,y=p[0]
        out.append(f'<g transform="translate({x} {y}) scale({1 if is_main else .5})">'
                   f'<rect x="-18" y="-7" width="36" height="14" fill="{INK}"/>')
        for j in range(2):
            for k in range(3):
                out.append(f'<rect x="{-18+6*(k*2+j)}" y="{-6+6*j}" width="6" height="6" fill="white"/>')
        out.append('</g>')
    if level!=FLOOR:
        for i in [30,45,55,65]:
            out.append(arrow(p,i,1 if is_main else .51))
    return ''.join(out)


def render(data):
    points=data['estimate']
    out=['''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 850" width="1280" height="850"
 role="img" aria-labelledby="title desc">
<title id="title">Drift City, Elizabeth South. Estimated path from onboard footage</title>
<desc id="desc">Starting at the stripe, turn right by the shutters, climb the wall side, sweep right on the upper deck, descend and turn left under the deck before returning right. The two levels overlap. No measured scale.</desc>
<defs><pattern id="grid" width="30" height="30" patternUnits="userSpaceOnUse"><circle cx="1" cy="1" r="1" fill="#243346"/></pattern></defs>
<g font-family="Helvetica Neue, Helvetica, Arial, sans-serif" stroke-linecap="round" stroke-linejoin="round">''',
         f'<rect width="1280" height="850" fill="{INK}"/>',
         text(46,44,'APEX KART LAB   /   CIRCUIT RESEARCH',14,FLOOR,True,2.5),
         text(44,96,'Drift City',46,WHITE,True),text(259,94,'Elizabeth South, SA',23,MUTED),
         text(1230,51,'ONBOARD RECONSTRUCTION',15,WHITE,True,1.8,'end'),
         text(1230,84,'Estimated camera path   /   Relative scale',18,MUTED,False,0,'end'),
         '<path d="M46 122H1234 M46 749H1234" stroke="#344457"/>',
         '<rect x="46" y="143" width="785" height="585" fill="url(#grid)"/>']
    p=project(points,PLAN)
    out.append('<g id="paths"></g>')
    out.append(draw(points,PLAN))
    # Leaders identify sections in the film, never measured object footprints.
    def leader(i,mid,end):
        out.append(line([p[i],mid,end],MUTED,1.3))
        x,y=p[i]
        out.append(f'<circle cx="{x}" cy="{y}" r="4" fill="{WHITE}" stroke="{INK}" stroke-width="2"/>')
    leader(10,(530,202),(381,202))
    out.extend([text(380,188,'Right at the shutters',20,WHITE,True),
                text(380,226,'Into the climb',16,MUTED)])
    leader(64,(201,280),(65,280))
    out.extend([text(64,265,'Upper right arc',20,DECK,True),
                text(65,306,'Lit chevrons',16,MUTED)])
    out.append(line([(395,418),(p[0][0]-19,418)],MUTED,1.3))
    out.append(text(395,402,'Chequered stripe',18,WHITE,True))
    leader(74,(238,491),(190,491))
    out.append(text(190,515,'Descent',18,WHITE,True))
    leader(22,(779,364),(809,364))
    out.append(text(817,343,'Climb',18,WHITE,True,0,'end'))
    leader(47,(291,705),(218,705))
    out.append(text(203,711,'High straight',18,DECK,True,0,'end'))
    leader(90,(661,645),(799,645))
    out.extend([text(668,630,'Covered left',18,FLOOR,True),text(668,669,'Under the deck',16,MUTED)])
    for y,col,label,short in [(143,DECK,'Upper deck','Climb to descent'),(445,FLOOR,'Ground floor','Descent to climb')]:
        out += [f'<rect x="858" y="{y}" width="376" height="283" rx="8" fill="{PANEL}"/>',
                text(881,y+34,label,20,col,True),
                text(1211,y+33,short,15,MUTED,False,0,'end'),
                draw(points,(1106,y+152,9.7),col)]
    out += ['<g id="cursor"></g>']
    for x,label,c in [(48,'Ground floor',FLOOR),(254,'Upper deck',DECK),(448,'Ramp zones',RAMP)]:
        out += [line([(x,787),(x+32,787)],c,6,'stroke-dasharray="4 8"' if c==RAMP else ''),
                text(x+48,793,label,18,WHITE,True)]
    out += [text(1233,792,'3 laps fitted   /   4 more compared   /   1 recording',17,MUTED,False,0,'end'),
            text(46,825,'Line shows camera travel only. Ramp ends and overlap are approximate. Track edges, height and compass orientation remain unknown.',16,MUTED),
            '</g></svg>']
    return '\n'.join(out)+'\n'


def landmarks(data, matches):
    # Never influence the solve with these six checks. Timestamps are directly
    # from source-view matching and use the original MP4 clock.
    with matches.open() as source:
        rows=list(csv.DictReader(source))
    for p in data['passes']:
        a,b=[p['start_s']+frame/60 for frame in p['stripe_frames']]
        row,=[r for r in rows if abs(float(r['stripe_s'])-a)<.101 and abs(float(r['return_s'])-b)<.101]
        times=[float(row[k+'_s']) for k in ['shutters','climb','high_wall','chevrons','under_deck','opening']]
        if row['order']!='ordered' or not all(x<y for x,y in zip([a]+times,times+[b])):
            raise ValueError('Check source views before updating the viewer')
        p['views']=times


def write(folder):
    data=json.loads((folder/'drift-fit.json').read_text())
    landmarks(data,Path(__file__).resolve().parents[3]/'Validation/Rentals/drift-matches.csv')
    svg=render(data)
    (folder/'drift-map.svg').write_text(svg)
    template=Path(__file__).with_name('viewer.html').read_text()
    payload=dict(frame=PLAN,period=data['sample_period_s'],
                 passes=[{k:p[k] for k in ('start_s','stripe_frames','role','station','aligned','rms','candidates','views')}
                         for p in data['passes']])
    (folder/'drift-viewer.html').write_text(template.replace('<!--MAP-->',svg).replace(
        '/*DATA*/null',json.dumps(payload,separators=(',',':'))))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder',type=Path)
    write(parser.parse_args().folder)
