"""Compare exported Canberra barrier faces to hand-picked image gates. No survey units."""
import csv
import math
from pathlib import Path
import sys

folder = Path(sys.argv[1])
def records(name):
    with (folder/name).open() as f:
        return list(csv.DictReader(f))
def point(row):
    return complex(float(row['x']),float(row['y']))
o,u,v = map(point, records('canberra-frame.csv'))
def cross(a,b):
    return (a.conjugate()*b).imag
def pixel(p):
    return complex(cross(p-o,v),cross(u,p-o))*1000/cross(u,v)
paths = [[],[],[]]
for row in records('canberra.csv'):
    normal = complex(-float(row['forward_y']),float(row['forward_x']))
    for path,side in zip(paths,(-1,0,1)):
        path.append(pixel(point(row)+side*normal*float(row['width'])/2))

def intersect(path,a,b):
    hits = []
    for i,p in enumerate(path):
        step = path[(i+1)%len(path)]-p
        den = cross(b-a,step)
        if abs(den)<1e-8:
            continue
        along = cross(p-a,b-a)/den
        fraction = cross(p-a,step)/den
        if 0 <= along < 1 and -0.5 < fraction < 1.5:
            hits.append(fraction)
    if not hits:
        raise ValueError('No crossing at '+str(a))
    return min(hits,key=lambda t:abs(t-0.5))

gates = [('Stripe',964+642j,1057+632j),('T1–2',855+436j,855+509j),
         ('T5–6',440+278j,440+360j),('T6–7',175+443j,281+443j),
         ('T9–10',689+599j,689+665j),('T11–12',627+702j,627+771j),
         ('T12–13',286+825j,377+825j),('T14–15',753+834j,753+906j)]
def path_data(points):
    return ' '.join(f'{p.real:.1f},{p.imag:.1f}' for p in points)
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="1100" viewBox="0 0 1280 1100">',
       '<title>Canberra · model in operator image space · orange marks are source cross sections</title>',
       '<rect width="100%" height="100%" fill="#101921"/>']
for path in (paths[0],paths[2],paths[1]):
    colour = '#c9f053' if path is paths[1] else '#6c889c'
    svg.append(f'<polygon fill="none" stroke="{colour}" stroke-width="3" points="{path_data(path)}"/>')
results = []
with (folder/'gates.csv').open('w') as f:
    out = csv.writer(f,lineterminator='\n')
    out.writerow(['gate','u1','v1','u2','v2','centre_pct','span_pct'])
    for name,a,b in gates:
        lo,mid,hi = [intersect(p,a,b) for p in paths]
        errors = ((mid-.5)*100,(abs(hi-lo)-1)*100)
        results.append(errors)
        out.writerow([name,a.real,a.imag,b.real,b.imag,*[round(z,2) for z in errors]])
        svg.append(f'<polyline stroke="#ef9756" stroke-width="4" points="{path_data([a,b])}"/>')
svg.append('</svg>')
(folder/'fit.svg').write_text('\n'.join(svg))
for title,vals in zip(('centre','span'),zip(*results)):
    print(title,'RMS %.2f%%, max %.2f%% of drawn span' % (math.sqrt(sum(z*z for z in vals)/len(vals)),max(map(abs,vals))))
