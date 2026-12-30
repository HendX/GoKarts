"""Solve the local recording offline. Output goes to a scratch folder outside releases."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

import numpy as np
import camera

HERE = Path(__file__).resolve().parent
SOURCE = 'drift.video.qA35SE1ghsw'
ROOT = HERE.parents[2]
# Start, duration, two stripe view keyframes, in source clock / 9-frame units.
# First three are fit windows. Last four are separate repeatability checks.
WINDOWS = [(17,24,12,149), (202,21,10,131), (379,21,12,127),
           (56,21,11,133), (111,21,10,133), (256,21,9,127), (414,21,9,126)]


def extract(exe, movie, start, duration):
    cmd = ['ffmpeg', '-loglevel', 'error', '-ss', str(start), '-t', str(duration),
           '-i', str(movie.resolve()), '-vf', 'scale=864:486:flags=area',
           '-an', '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-']
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as stream, tempfile.TemporaryFile() as data:
        subprocess.run([exe], stdin=stream.stdout, stdout=data, check=True)
        if stream.wait():
            raise ValueError('Cannot decode recording')
        data.seek(0)
        z = np.loadtxt(data)
    if not np.array_equal(np.unique(z[:,0]), np.arange(duration*60)):
        raise ValueError('Missing frame in window')
    return z


def verify(movie):
    record = json.loads((ROOT/'Validation/Circuits/evidence.json').read_text())['sources'][SOURCE]
    h = hashlib.sha256()
    with movie.open('rb') as src:
        for chunk in iter(lambda: src.read(1024*1024), b''):
            h.update(chunk)
    if h.hexdigest() != record['sha256']:
        raise ValueError('The clock, lens and window selection require the reviewed local encode')


def solve(movie, folder):
    verify(movie)
    folder.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp)/'features'
        subprocess.run(['c++','-std=c++17','-O3',HERE/'features.cpp','-o',exe],check=True)
        for index,(start,duration,a,b) in enumerate(WINDOWS):
            data = extract(exe, movie, start, duration)
            pairs = camera.pairs_from_tracks(data)
            if index == 0:
                lens = camera.calibration(pairs[::2])
                print('Initial lens', lens, flush=True)
            motion = np.array([camera.relative_pose(*[camera.mat(lens,p) for p in pair])
                               for pair in pairs])
            for mode,tie in [('free',None),('tied',(a,b))]:
                fit = camera.bundle(data,motion,lens,tie)
                if not all(np.isfinite(v).all() for v in fit.values()):
                    raise ValueError('Nonfinite solve')
                np.savez(folder/f'{start}-{mode}.npz', **fit)
                print(start,mode,'median pixel residual',np.median(np.sqrt(fit['ss'])),flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie', type=Path)
    parser.add_argument('scratch', type=Path)
    args = parser.parse_args()
    solve(args.movie, args.scratch)
