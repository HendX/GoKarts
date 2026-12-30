"""Reduce seven independent window solves to a non-metric, auditable route study."""
import argparse
import csv
import json
from pathlib import Path
import numpy as np
from scipy.optimize import least_squares
from reconstruct import WINDOWS, SOURCE

STATIONS = np.arange(101)
FIT = 3


def at_station(arc, points):
    return np.column_stack([np.interp(STATIONS, arc, col) for col in points.T])


def fit_plane(fit, a, b):
    """Estimate down while allowing a separate floor and deck.
    The approximate ramp windows were picked from the film. No height is prescribed.
    """
    C = fit['C']
    phase = (np.arange(len(C))-a)/(b-a)
    level = np.interp(phase, [.16,.27,.70,.80], [0,1,1,0])
    design = np.c_[C[:,0], C[:,2], np.ones(len(C)), level]
    slope = least_squares(lambda x: design @ x-C[:,1], [0.,0.,0.,-1.7],
                          loss='soft_l1', f_scale=.2).x
    down = np.array([-slope[0],1,-slope[1]])
    down /= np.linalg.norm(down)
    right = np.cross(down,fit['R'][a,:,2])
    right /= np.linalg.norm(right)
    basis = np.array([right,-np.cross(right,down),-down])
    xyz = (C[a:b+1]-C[a]) @ basis.T
    ds = np.linalg.norm(np.diff(xyz[:,:2], axis=0), axis=1)
    scale = 100 / ds.sum()
    arc = np.r_[0., np.cumsum(ds)] * scale
    return xyz*scale, arc, basis*scale


def candidates(fit, a, b, basis, path, arc):
    """Triangulated corners next to turquoise/yellow pixels. May contain background."""
    z, C, P, ss, A, F = [fit[key] for key in ('z','C','P','ss','A','F')]
    depth = np.linalg.norm(P[A]-C[F], axis=1)
    good = (ss<36) & (z[:,3]>100) & (z[:,4]>5) & (depth<9) & (depth>1.1)
    enough = (np.bincount(A,weights=good)>1) & (np.bincount(A,weights=ss>36)<.35*np.bincount(A))
    frames = np.bincount(A,weights=F) / np.bincount(A)
    points = (P-C[a]) @ basis.T
    delta = points - path[np.clip(np.rint(frames).astype(int)-a, 0, b-a)]
    dist = np.linalg.norm(delta[:,:2],axis=1)
    keep = (enough & (frames>=a) & (frames<=b) & (dist<6.7) & (dist>1)
            & (delta[:,2]<.2) & (delta[:,2]>-1.35))
    at = np.interp(frames[keep],np.arange(a,b+1),arc)
    return np.c_[points[keep,:2],at]


def align(q, ref):
    # One rigid fit only. No reflection or local corner warping.
    A,B = q[:,:2],ref[:,:2]
    u,_,v = np.linalg.svd((A-A.mean(axis=0)).T @ (B-B.mean(axis=0)))
    rot = u @ v
    if np.linalg.det(rot)<.999:
        raise ValueError('Reflection needed. Recheck handedness.')
    return rot,B.mean(axis=0)-A.mean(axis=0)@rot


def transform(p, rot, offset):
    return np.c_[p[:,:2] @ rot + offset,p[:,2]]


def rounded(data):
    return np.round(data,4).tolist()


def reduce_window(scratch, window):
    start,duration,a,b = window
    report = dict(start_s=start, end_s=start+duration, stripe_frames=[9*a,9*b])
    for mode in ('free','tied'):
        with np.load(scratch/f'{start}-{mode}.npz') as fit:
            p,arc,basis = fit_plane(fit,a,b)
            report[mode] = dict(median_px=round(float(np.median(np.sqrt(fit['ss']))),3),
                                lens=rounded(fit['intr']),
                                gap=round(float(np.linalg.norm(p[-1,:2]-p[0,:2])),3),
                                xyz=rounded(p))
            if mode=='tied':
                report['landmarks'] = len(fit['P'])
                cloud = candidates(fit,a,b,basis,p,arc)
    return report, arc, p, cloud


def build(scratch):
    windows = [reduce_window(scratch,w) for w in WINDOWS]
    traces = [at_station(arc,p) for _,arc,p,_ in windows]
    ref = traces[0]
    for _ in range(6):
        ref = np.mean([transform(p,*align(p,ref)) for p in traces[:FIT]],axis=0)
    passes = []
    for i,(report,arc,p,cloud) in enumerate(windows):
        reg = align(traces[i],ref)
        delta = np.linalg.norm((transform(traces[i],*reg)-ref)[:,:2],axis=1)
        report.update(role='fit' if i<FIT else 'check', station=rounded(arc),
                      aligned=rounded(transform(p,*reg)), candidates=rounded(transform(cloud,*reg)),
                      mean=round(float(delta.mean()),3), rms=round(float(np.sqrt((delta**2).mean())),3),
                      maximum=round(float(delta.max()),3), largest_at=int(delta.argmax()))
        passes.append(report)
        print(report['start_s'],report['role'],report['landmarks'],len(cloud),
              report['free']['gap'],report['tied']['gap'],report['tied']['median_px'],
              report['rms'], report['maximum'],report['largest_at'])
    return dict(source=SOURCE, units='Each horizontal camera path spans 100 relative units. No metres or compass.',
                axes='x right, y down on plan, z up. First window fixes orientation. No survey datum.',
                interpretation='Estimated camera trace only. Candidate points are x, y and observation station. No verified edges or heights.',
                sample_period_s=.15, estimate=rounded(ref), passes=passes)


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('scratch',type=Path)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    result=build(args.scratch)
    args.output.mkdir(exist_ok=True,parents=True)
    (args.output/'drift-fit.json').write_text(json.dumps(result,allow_nan=False,separators=(',',':'))+'\n')
    with (args.output/'drift-path.csv').open('w') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow(['camera_station','relative_x','relative_y','relative_z_unreliable','phase_estimate'])
        for i,(x,y,z) in enumerate(result['estimate']):
            w.writerow([i,x,y,z,'floor' if i<16 or i>=80 else 'climb' if i<26 else 'deck' if i<70 else 'descent'])
