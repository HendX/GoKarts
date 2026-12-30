"""Research only. Hand-picked centreline anchors on the operator illustration.
Coordinates in the 1280 x 720 browser capture, y down. No world registration.
"""
import csv
import json
import math
from pathlib import Path

root = Path(__file__).resolve().parents[2] / 'Validation/Circuits'
name = 'OZ EKARTS · Holden Hill · Indoor'
ref = json.loads((root/'evidence.json').read_text())['sources']['oz.diagram']
assert name in ref['supports']
# Each group brackets one numbered bend. Long straights connect successive groups.
beam = (422,350)
bends = [
 [(422,225),(426,185),(440,144),(465,103),(499,68),(523,57),(547,54)],
 [(792,54),(812,58),(830,70),(841,88),(844,107),(837,131),(819,151),(793,159)],
 [(621,159),(596,162),(575,174),(558,196),(553,224)],
 [(553,363),(556,379),(567,394),(587,400),(605,395),(617,382),(622,364)],
 [(622,295),(626,274),(637,258),(654,246),(676,242)],
 [(745,242),(776,246),(803,261),(821,286),(829,319)],
 [(829,483),(825,498),(812,514),(794,520),(776,516),(763,502),(759,482)],
 [(759,376),(756,363),(747,354),(734,350),(722,354),(713,363),(710,376)],
 [(710,471),(706,493),(697,511),(682,523),(662,527)],
 [(478,527),(456,523),(438,510),(426,494),(422,472)]]
points = [beam] + sum(bends,[]) + [beam]
def sign(group):
    a,b,c = group[0],group[len(group)//2],group[-1]
    return 'R' if (b[0]-a[0])*(c[1]-a[1]) > (b[1]-a[1])*(c[0]-a[0]) else 'L'
sequence = ''.join(map(sign,bends))
chords = sum(math.dist(a,b) for a,b in zip(points,points[1:]))
print('diagram',sequence,'approximate chord sum px',round(chords))
with (root/'sequences.csv').open() as source:
    routes = [r for r in csv.DictReader(source) if r['name']==name]
assert len(routes)==1 and routes[0]['reverse']=='false'
for row in routes:
    model = row['model_turns']
    offsets = [sum(a!=b for a,b in zip(sequence,model[k:]+model[:k])) for k in range(len(model))]
    print('reverse',row['reverse'],model,'disagreements at stripe',offsets[0],'best cyclic',min(offsets),'shift',offsets.index(min(offsets)))
    assert len(model)==len(sequence) and offsets[0]==0
scale = float((root/'holden-scale.txt').read_text())
with (root/'holden.csv').open() as f:
    trace = [(422-float(p['y'])/scale,350-float(p['x'])/scale) for p in csv.DictReader(f)]
trace.append(trace[0])
def error(p,a,b):
    dx,dy = b[0]-a[0],b[1]-a[1]
    t = max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy)))
    return math.dist(p,(a[0]+t*dx,a[1]+t*dy))
errors = [min(error(p,a,b) for a,b in zip(trace,trace[1:])) for p in points[:-1]]
print('Same diagram, anchors / RMS px / peak px',len(errors),math.sqrt(sum(e*e for e in errors)/len(errors)),max(errors))

svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="355 10 545 615" width="545" height="615">'
svg += '<rect x="355" y="10" width="545" height="615" fill="#101922"/>'
svg += '<polyline fill="none" stroke="#5be1c8" stroke-width="5" stroke-linejoin="round" points="'+' '.join(f'{x},{y}' for x,y in trace)+'"/>'
svg += ''.join(f'<circle cx="{x}" cy="{y}" r="2.5" fill="#ff731a"/>' for x,y in points)
svg += '<path d="M408 350h28 M412 325l10 -16 10 16" fill="none" stroke="white" stroke-width="3"/>'
svg += '<g fill="white" font-size="15" font-family="sans-serif"><text x="442" y="356">S/F</text>'
for i,(x,y) in enumerate([(430,110),(858,108),(542,163),(581,425),(603,245),(818,250),(788,545),(723,327),(665,498),(390,525)]):
    svg += f'<text x="{x}" y="{y}">{i+1} {sequence[i]}</text>'
svg += '<text x="380" y="579">Holden Hill · Model (teal) and plan anchors (orange)</text>'
svg += '<text x="380" y="601">Direction inferred from turn numbering</text></g></svg>'
(root/'holden-trace.svg').write_text(svg+'\n')
