"""Compare exported centre samples against the supplied JPEG. Requires Pillow."""
import csv
import hashlib
import sys
from pathlib import Path
from statistics import median
from PIL import Image

root = Path(__file__).resolve().parents[2] / 'Validation/Circuits'
source = Path(sys.argv[1])
if hashlib.sha256(source.read_bytes()).hexdigest() != '5786eaaa78d055a9e63816fbc3d143846b731db4e3568b253ded8f2f97426656':
    raise ValueError('Expected 1215 x 1280 Oxley plan crop')
pixels = Image.open(source).convert('RGB').load()
scale = float((root / 'oxley-scale.txt').read_text())
errors, spans = [], []
with (root / 'oxley.csv').open() as f:
    for row in csv.DictReader(f):
        x, y = 312-float(row['y'])/scale, 785-float(row['x'])/scale
        dx, dy = float(row['forward_x']), -float(row['forward_y'])
        def reach(side):
            for k in range(81):
                c = pixels[round(x+side*k*dx), round(y+side*k*dy)]
                if max(c)-min(c)>35 or not 28 < sum(c)/3 < 205:
                    return k
            raise ValueError('No strip found at '+row['station'])
        a,b = reach(1),reach(-1)
        errors.append(abs(a-b)/2)
        spans.append(a+b-1)
print('Samples, median grey span, median and max centre offset (px):',
      len(errors),median(spans),median(errors),max(errors))
