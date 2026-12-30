"""Measure sampled PowerPlay deck coverage in CircuitReview exports, in metres."""
import csv
import math
import sys
from itertools import groupby
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / 'Validation/Circuits'


def rows(name):
    with (ROOT / (name+'.csv')).open() as stream:
        return list(csv.DictReader(stream))


def report():
    aprons = rows('pit-aprons')
    names = list(dict.fromkeys(p['name'] for p in aprons))
    assert len(names) == 6
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1040" height="1260" viewBox="0 0 1040 1260">',
             '<rect width="1040" height="1260" fill="#081a1b"/>',
             '<g font-family="Helvetica,Arial,sans-serif" fill="#fff3d8">',
             '<text x="40" y="50" font-size="29" font-weight="bold">Indoor preview   /   Deck and pit review</text>',
             '<text x="40" y="85" font-size="17">Game geometry in metres   ·   Start at the cyan dot   ·   Shaded bars show lower centreline under deck</text>',
             '<text x="40" y="115" font-size="17">Lower road     <tspan fill="#ff8849">Raised road</tspan>     <tspan fill="#cba7ff">Pit area only</tspan>     Height exaggerated in side profiles. All dimensions estimated.</text>']
    for index,name in enumerate(names):
        road = [{k:float(v) for k,v in r.items()} for r in rows(name)]
        pit = [(float(p['x']),float(p['y'])) for p in aprons if p['name']==name]
        xy = [(p['x'],p['y']) for p in road]
        assert len(pit)==4 and len(road)==400
        # Half-metre samples. Include fascia on the upper level. Count lower
        # centreline, not both edges, for the length beneath the structure.
        high = [i for i,p in enumerate(road) if p['height']>1.4]
        covered = []
        overlap = 0
        for i,p in enumerate(road):
            if p['height']>0:
                continue
            gap = min(math.dist(xy[i],xy[j])-road[j]['width']/2-0.30 for j in high)
            if gap<0:
                covered.append(i)
            if gap<p['width']/2:
                overlap += 1
        spans = [[i for _,i in group] for _,group in groupby(enumerate(covered),lambda pair:pair[1]-pair[0])]
        assert len(spans)==2, name
        length = len(covered)/2
        print(name,[(g[0]/2,(g[-1]+1)/2) for g in spans],length,overlap/2)
        parts.append(f'<g transform="translate({25+index%2*502} {138+index//2*370})">')
        parts.append('<path d="M0 0H480" stroke="#4f6663"/>')
        parts.append(f'<text x="14" y="33" font-size="23" font-weight="bold">{name}</text>')
        parts.append(f'<text x="465" y="32" font-size="16" text-anchor="end">{length:g} m beneath deck</text>')
        def mid(values):
            return (min(values)+max(values))/2
        xs,ys = zip(*(xy+pit))
        scale = min(410/(max(xs)-min(xs)+7),196/(max(ys)-min(ys)+7))
        def project(x,y):
            return f'{240+(x-mid(xs))*scale:.1f},{143-(y-mid(ys))*scale:.1f}'
        parts.append('<polygon fill="#8a59d5" stroke="#dfbeff" points="'+' '.join(project(*p) for p in pit)+'"/>')
        for top,color in [(False,'#fff3d8'),(True,'#ff7835')]:
            ids = [i for i,r in enumerate(road) if (r['height']>0.2)==top]
            path = ''.join(('M' if i-1 not in ids else 'L')+project(*xy[i])+'L'+project(*xy[(i+1)%len(road)]) for i in ids)
            for width,paint in [(6.35,'#081a1b'),(5.75,color)]:
                parts.append(f'<path d="{path}" fill="none" stroke="{paint}" stroke-width="{width*scale:.2f}" stroke-linejoin="round"/>')
        x,y = project(*xy[0]).split(',')
        parts.append(f'<circle cx="{x}" cy="{y}" r="5" fill="#00dfe8" stroke="#081a1b"/>')
        for g in spans:
            parts.append(f'<rect x="{40+g[0]}" y="255" width="{len(g)}" height="43" fill="#247876"/>')
        profile = ' '.join(f'{40+i},{296-p["height"]*12:.2f}' for i,p in enumerate(road))
        parts.append(f'<polyline points="{profile}" fill="none" stroke="#ff8443" stroke-width="3"/>')
        parts.append('<g font-size="13" text-anchor="middle">')
        for s in range(0,201,50):
            parts.append(f'<text x="{40+s*2}" y="316">{s}</text>')
        parts.append(f'<text x="240" y="343">3.2 m rise   ·   {overlap/2:g} m with at least partial road overlap</text></g></g>')
    return '\n'.join(parts+['</g></svg>',''])


if __name__ == '__main__':
    path = ROOT/'deck-review.svg'
    value = report()
    if '--check' in sys.argv:
        assert path.read_text()==value, 'Stale deck review'
    else:
        path.write_text(value)
