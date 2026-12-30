"""Find repeat views in the original qA35SE1ghsw reference. No images are exported.

python3 -B Tools/Validation/drift_video.py /path/to/source.mp4 > /tmp/matches.csv
Compare with Validation/Rentals/drift-matches.csv and inspect the frames before use.
"""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import subprocess
import sys

SOURCE = 'drift.video.qA35SE1ghsw'
REGISTER = Path(__file__).resolve().parents[2] / 'Validation/Circuits/evidence.json'
# One hand-reviewed traversal, in tenths of a second. These are views, not apices.
VIEWS = {'stripe': 188, 'shutters': 204, 'climb': 228, 'high_wall': 270,
         'chevrons': 305, 'under_deck': 352, 'opening': 384}


def decode(path, digest):
    h = hashlib.sha256()
    with path.open('rb') as src:
        for chunk in iter(lambda: src.read(1024*1024), b''):
            h.update(chunk)
    if h.hexdigest() != digest:
        raise ValueError('Different recording or encode. Recheck clock and reference frames.')
    # This exact encode has zero start PTS and 60 fps. Exclude most of the kart.
    data = subprocess.check_output([
        'ffmpeg', '-v', 'error', '-i', str(path.resolve()), '-an',
        '-vf', "select='not(mod(n,6))',crop=1920:840:0:0,scale=48:21:flags=area,format=gray",
        '-fps_mode', 'passthrough', '-f', 'rawvideo', '-'])
    size = 48*21
    if len(data) != 4855*size:
        raise ValueError('Incomplete 10 Hz decode')
    return [data[i:i+size] for i in range(0, len(data), size)]


def residuals(frames, station):
    """Weighted luma MAE over a short approach, centre and departure."""
    errors = [0.0]*len(frames)
    for offset, weight in ((-3, 0.25), (0, 0.5), (3, 0.25)):
        ref = frames[station+offset]
        for i in range(3, len(frames)-3):
            errors[i] += weight*sum(abs(a-b) for a,b in zip(frames[i+offset],ref))/len(ref)
    errors[:3] = errors[-3:] = [float('inf')]*3
    return errors


def stripe_views(scores):
    # Clip-specific cut between reviewed stripe and upper-deck lookalikes.
    # Suppress adjacent frames of one pass. No expected lap time or count.
    accepted = []
    for i in sorted(range(len(scores)), key=scores.__getitem__):
        if scores[i] > 33:
            break
        if all(abs(i-j) > 25 for j in accepted):
            accepted.append(i)
    return sorted(accepted)


def matches(costs):
    stripes = stripe_views(costs['stripe'])
    if len(stripes) < 2:
        raise ValueError('No recurring stripe views')
    for start, end in zip(stripes, stripes[1:]):
        # Independent searches across the entire interval. Never force order.
        picks = {'stripe': start}
        for key, scores in costs.items():
            if key != 'stripe':
                picks[key] = min(range(start+1, end), key=scores.__getitem__)
        ticks = list(picks.values())
        ordered = all(a < b for a,b in zip(ticks, ticks[1:]))
        yield [*(f'{i/10:.1f}' for i in ticks), f'{end/10:.1f}',
               *(f'{costs[k][i]:.2f}' for k,i in picks.items()),
               'ordered' if ordered else 'inspect']


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie', type=Path)
    args = parser.parse_args()
    source = json.loads(REGISTER.read_text())['sources'][SOURCE]
    images = decode(args.movie, source['sha256'])
    writer = csv.writer(sys.stdout, lineterminator='\n')
    writer.writerow([*(k+'_s' for k in VIEWS), 'return_s', *(k+'_mae' for k in VIEWS), 'order'])
    writer.writerows(matches({k: residuals(images,t) for k,t in VIEWS.items()}))
