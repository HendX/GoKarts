"""Compare AccessReview's sampled road to local visual picks. No image required."""
from pathlib import Path
import argparse
import csv
import math
import statistics


def project_gap(p, a, b):
    d = b-a
    t = min(1, max(0, ((p-a)/d).real)) if d else 0
    return abs(p-a-t*d)


def check(folder, output):
    landmarks = Path(__file__).resolve().parents[2] / 'Validation/Pooraka/landmarks.csv'
    with landmarks.open() as f:
        targets = [(r['section'], complex(float(r['x_px']), float(r['y_px']))) for r in csv.DictReader(f)]
    sections = {}
    with (folder/'pooraka.csv').open() as f:
        for row in csv.DictReader(f):
            sections.setdefault(row['road'], []).append(complex(float(row['x']), float(row['y'])))
    road = sections['circuit']
    edges = list(zip(road, road[1:] + road[:1]))
    scale = 393 / sum(abs(b-a) for a, b in edges)
    errors = [min(project_gap(p,a,b) for a,b in edges) for _,p in targets]
    rms = math.sqrt(statistics.mean(e*e for e in errors))
    print(f'{len(errors)} local picks, mean {statistics.mean(errors):.2f} px, RMS {rms:.2f} px, max {max(errors):.2f} px')
    print(f'Approximate scale {scale:.5f} m/px under 393 m constraint. Same-image fit only.')
    # All source paths are in screenshot pixels. Keep the two apron
    # branches separate here too. A single polyline would cross the shed.
    svg = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 590 788" width="590" height="788">',
           '<title>Pooraka — game road and local reference points, west up</title>',
           '<rect width="590" height="788" fill="#161e25"/>',
           '<g transform="translate(0 -258)" stroke-linejoin="round" fill="none">']
    def draw(key, width, color, extra=''):
        line = ' '.join(f'{p.real:.1f},{p.imag:.1f}' for p in sections[key])
        if key == 'circuit':
            line += ' '+line.split()[0]
        svg.append(f'<polyline points="{line}" stroke="{color}" stroke-width="{width:.2f}" {extra}/>')
    for key in ['access','launch']:
        draw(key, 3.7/scale, '#266571')
    draw('circuit', 6/scale+2, '#778390')
    draw('circuit', 6/scale, '#364451')
    for key in ['access','launch']:
        draw(key, 2, '#6ce4f4','stroke-dasharray="5 3"')
    draw('circuit', 1.8, '#f4fbff')
    for (_,p),e in zip(targets, errors):
        svg.append(f'<circle cx="{p.real:.1f}" cy="{p.imag:.1f}" r="4.1" fill="#ffce63" stroke="#182332"><title>{e:.1f} px</title></circle>')
    svg.extend(['</g><g font-family="Helvetica, sans-serif" font-size="14" fill="#f4fbff">',
                '<text x="28" y="37" font-weight="bold" font-size="18">PRO KARTS  /  POORAKA</text>',
                '<text x="557" y="36" text-anchor="end">West up     N →</text>',
                '<text x="28" y="742">White   Game centreline</text>',
                '<text x="232" y="742" fill="#ffce63">Gold   Visual picks</text>',
                '<text x="407" y="742" fill="#6ce4f4">Blue   Pit estimates</text>',
                '<text x="28" y="770" fill="#b5c7d5">Local image comparison only   /   393 m lap constraint   /   6 m model width</text>',
                '</g></svg>'])
    output.write_text('\n'.join(svg)+'\n')
    if max(errors) > 8:
        raise ValueError('Route has moved more than eight pixels from a reference point')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('access_dir', type=Path)
    parser.add_argument('svg', type=Path)
    args = parser.parse_args()
    check(args.access_dir, args.svg)
