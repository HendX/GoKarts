"""Test dependence on the monocular motion prior for the three fitting windows."""
import argparse
from pathlib import Path
import subprocess
import tempfile

import numpy as np

import camera
import reconstruct
from export import FIT, align, at_station, fit_plane, transform


def trace(result, a, b):
    path, arc, _ = fit_plane(result, a, b)
    return at_station(arc, path)


def sensitivity(movie, scratch):
    reconstruct.verify(movie)
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp)/'features'
        subprocess.run(['c++','-std=c++17','-O3',reconstruct.HERE/'features.cpp','-o',exe],check=True)
        for i, (start,duration,a,b) in enumerate(reconstruct.WINDOWS[:FIT]):
            data = reconstruct.extract(exe, movie, start, duration)
            pairs = camera.pairs_from_tracks(data)
            if i == 0:
                lens = camera.calibration(pairs[::2])
            motion = np.array([camera.relative_pose(*[camera.mat(lens,p) for p in pair])
                               for pair in pairs])
            with np.load(scratch/f'{start}-tied.npz') as base:
                reference = trace(base,a,b)
            for weight in (400,40,1600):
                fit = camera.bundle(data, motion, lens, (a,b), step_weight=weight)
                path = trace(fit,a,b)
                moved = transform(path,*align(path,reference))
                delta = np.linalg.norm((moved-reference)[:,:2],axis=1)
                if weight==400 and delta.max()>.001:
                    raise ValueError('Could not reproduce fit before varying prior')
                print(start,weight,round(float(np.sqrt(np.mean(delta**2))),4),
                      round(float(np.max(delta)),4),int(delta.argmax()),flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie',type=Path)
    parser.add_argument('scratch',type=Path)
    args=parser.parse_args()
    sensitivity(args.movie,args.scratch)
