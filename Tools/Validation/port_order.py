"""Test the published Auscarts directional cues against both trace traversals.
Use the depicted front straight as the origin. No claim about metric radii."""
import cmath
import math
from pathlib import Path
import re

source = Path('Sources/RacingCore/Auscarts.swift').read_text()
pixels = re.findall(r'V\(([\d.]+),([\d.]+)\)',source.split('static let turns')[0])
points = [complex(float(x),-float(y)) for x,y in pixels]
zones = [(int(a),int(c)) for a,c in re.findall(r'",(\d+),\d+,(\d+)\)',source)]
assert len(zones)==12
# Signs and exceeding a half turn are invariant under orientation-preserving
# linear rectification. Inspect raw pixels with image y flipped to point up.
def angle(i):
    return math.degrees(cmath.phase((points[(i+1)%len(points)]-points[i])/(points[i]-points[i-1])))
turns = [sum(angle(i) for i in range(a,b+1)) for a,b in zones]
for label,profile in [('forward',turns),('reverse',[-t for t in turns[::-1]])]:
    pair = ''.join('L' if x>0 else 'R' for x in profile[6:8])
    print(label, 'T4 over 180',abs(profile[3])>180,'T7–8',pair)
    assert (abs(profile[3])>180 and pair=='LR') == (label=='forward')
