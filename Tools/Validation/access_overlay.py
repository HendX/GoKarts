"""Compare AccessReview exports in the supplied drawings' local pixel frames."""
from pathlib import Path
import csv
import sys

old, new, out = map(Path,sys.argv[1:])
out.mkdir(exist_ok=True,parents=True)


def trace(folder,name):
    paths = {}
    for row in csv.DictReader((folder/(name+'.csv')).open()):
        paths.setdefault(row['road'],[]).append((float(row['x']),float(row['y'])))
    return paths


def chart(name,title,rect,picks,notes):
    a,b = trace(old,name),trace(new,name)
    x,y,w,h = rect
    scale = min(1000/w,610/h)
    height = int(h*scale)+200
    def xy(p):
        return (50+(p[0]-x)*scale,100+(p[1]-y)*scale)
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1100 {height}" width="1100" height="{height}" font-family="Helvetica,Arial,sans-serif" fill="#ebf1f7">',
           '<rect width="100%" height="100%" fill="#0c1720"/>',
           f'<text x="44" y="48" font-size="28" font-weight="bold">{title}</text>',
           '<text x="44" y="81" font-size="18">Circuit in grey    /    orange dashed 0.40.1    /    cyan 0.40.2    /    white access barriers</text>',
           f'<clipPath id="plan"><rect x="40" y="100" width="1020" height="{h*scale}"/></clipPath><g clip-path="url(#plan)">']
    for i in range(0,2600,50 if name=='monartoA' else 100):
        X,Y=xy((i,i))
        svg.append(f'<path d="M{X} 100v700 M40 {Y}h1020" stroke="#203440"/>')
    def line(points,color,width,dash='none'):
        coords = ' '.join('%.2f,%.2f'%xy(p) for p in points)
        svg.append(f'<polyline points="{coords}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linejoin="round" stroke-dasharray="{dash}"/>')
    line(b['circuit']+[b['circuit'][0]],'#455968',38 if name=='monartoA' else 72)
    for key,path in b.items():
        if key.startswith('rail'): line(path,'#d4d9de',1.6)
    for key in ['access','launch']:
        if key in b: line(b[key],'#44dcd3',7)
        if key in a: line(a[key],'#ff9745',3.5,'11 6')
    for point in picks:
        u,v = xy(point)
        svg.append(f'<circle cx="{u}" cy="{v}" r="6" stroke="#172531" stroke-width="2" fill="#e5ff8a"/>')
    svg += ['</g>',f'<text x="44" y="{height-59}" font-size="18" fill="#e5ff8a">{notes}</text>',
            f'<text x="44" y="{height-26}" font-size="16">Local image coordinates. Image picks are estimates. Neither the civil works nor race-day operation was surveyed.</text></svg>']
    (out/(name+'.svg')).write_text('\n'.join(svg)+'\n')


cross = [(355,370),(332,400),(306,450),(296,500),(318,620),(349,710),(358,790),(411,1800),(439,1830)]
chart('monartoA','Monarto  /  A Track  ·  clockwise',(14,394,544,238),
      [(280+(j-1108)/4,513+(548-i)/4) for i,j in cross],
      'Lime dots mark independent cross-sections registered from the pit aerial. Grid spacing 50 plan pixels.')
chart('park','Robinson Park  /  anticlockwise',(0,780,1380,980),
      [(275,1028),(315,880),(399,1554),(418,1680)],
      'Lime dots locate approximate wall openings. The in-grid stop and crew transfer are inferred. Grid spacing 100 pixels.')
