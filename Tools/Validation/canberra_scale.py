"""Recompute Canberra photo estimates from manual picks. No game data or lap times."""
import math
import statistics
import random
from pathlib import Path
from collections import defaultdict

root = Path(__file__).resolve().parents[2]
folder = root / "Validation/Canberra"
median = statistics.median
# Crop x,y,w,h, review width. All picks in review pixels, file seconds.
rear = (900,720,1040,204,1040)
front = (0,760,2560,600,1280)
pov = (0,0,1920,1080,860)
# clock, number, left/right floor, left/right bumper, bottom, hoop top, right rail top.
# 116.85 endpoints inferred across the pan, excluded from scale.
passes = [
    (116.85,16,402,1025,620,800,173,38,None),
    (117.20,23,325,948,759,936,173,42,None),
    (118.20,18,153,770,399,561,166,42,None),
    (171.10,23,395,1074,465,617,157,35,113),
    (171.55,23,357,1220,461,663,211,49,154),
    (175.90,76,379,1001,509,663,143,24,103),
    (176.16,76,365,1070,540,717,165,25,114),
]
# Station, roll slope, rail shoes near to far on each side.
rails = {
    9.24: ('Stripe',.08,(6,261),(276,214),(740,436),(501,220)),
    36.75: ('Stripe',.067,(5,286),(303,212),(841,416),(469,213)),
    36.85: ('Stripe',.07,(10,279),(295,214),(833,424),(476,215)),
    18.90: ('T5–6',.02,(0,217),(284,140),(735,431),(444,180)),
    19.18: ('T5–6',.025,(0,218),(310,148),(701,449),(453,178)),
    24.32: ('T9–10',.095,(4,343),(308,180),(852,325),(486,189)),
    24.75: ('T9–10',.015,(4,359),(178,209),(853,282),(479,197)),
    24.55: ('T9–10',.09,(3,370),(249,191),(853,311),(466,192)),
    27.85: ('T11–12',-.13,(6,404),(370,162),(854,200),(491,141)),
    28.35: ('T11–12',-.10,(5,382),(307,185),(855,253),(478,173)),
    28.10: ('T11–12',-.135,(4,407),(330,174),(816,218),(468,156)),
    30.85: ('T12–13',.005,(2,262),(246,184),(837,405),(441,193)),
    31.36: ('T12–13',-.03,(6,274),(301,196),(701,461),(544,196)),
    31.15: ('T12–13',.02,(1,256),(287,181),(693,480),(480,182)),
    33.85: ('T14–15',-.02,(7,267),(350,185),(654,420),(468,188)),
    34.00: ('T14–15',-.01,(6,271),(352,184),(738,471),(475,190)),
    34.15: ('T14–15',0,(10,274),(355,182),(767,477),(480,182)),
    34.55: ('T14–15',-.015,(8,269),(348,186),(765,480),(524,187)),
}
checks = {
    9.30: (480,320,[(135,64),(236,82),(339,100),(455,119),(578,141),(715,161),(853,182),(1001,201),(1155,223)]),
    36.98: (450,280,[(245,94),(333,105),(442,119),(548,133),(657,148),(773,162),(894,176),(1013,191),(1140,202)])
}
def cross(a,b):
    x,y,z = a
    u,v,w = b
    return (y*w-z*v,z*u-x*w,x*v-y*u)

def dot(a,b):
    return sum(x*y for x,y in zip(a,b))

def unit(a):
    return tuple(x/math.sqrt(dot(a,a)) for x in a)

def ground(picks, f=450, k=.08, roll=0):
    """Floor coordinates in camera heights. Both rails assumed parallel."""
    _,s,a,b,c,d = picks
    s += roll
    def ray(p):
        x,y = p[0]-430,p[1]-242
        g = 1+k*(x*x+y*y)/430**2
        return x*g,y*g,f
    u,v,w = cross(cross(ray(a),ray(b)),cross(ray(c),ray(d)))
    forward = unit((u/w,v/w,1))
    down = unit((-s,1,(s*u-v)/w))
    right = cross(down,forward)
    def project(p):
        r = ray(p)
        assert dot(down,r)>0
        return dot(right,r)/dot(down,r),dot(forward,r)/dot(down,r)
    return project

def estimate(picks,f=450,k=.08,roll=0):
    project = ground(picks,f,k,roll)
    return project(picks[4])[0]-project(picks[2])[0]

# Separate picks for the two closest paint views, reserved for scale.
paint_rails = {
    9.30: ('Paint',.08,(5,260),(270,214),(798,473),(509,223)),
    36.98: ('Paint',.07,(5,272),(283,217),(831,455),(494,218)),
}
panels = {33.85:((150,234),(274,205)),34.00:((63,258),(248,213))}

def calibrate(t,f=450,k=.08):
    # Derive roll from uniform paint spacing without assuming square paint,
    # perpendicularity to walls or a known cell size. A linear progression
    # has zero mean quadratic residual after fitting the endpoints.
    p = paint_rails[t]
    y,_,pts = checks[t]
    def errors(delta):
        project = ground(p,f,k,delta)
        xs = [project(((u+140)*860/1920,(v+y)*484/1080))[0] for u,v in pts]
        return [16*(x-xs[0])/(xs[-1]-xs[0])-2*i for i,x in enumerate(xs)]
    lo,hi = -.025,.075
    assert sum(errors(lo))>0>sum(errors(hi))
    for _ in range(12):
        mid = (lo+hi)/2
        if sum(errors(mid))>0:
            lo = mid
        else:
            hi = mid
    return estimate(p,f,k,mid),mid,max(map(abs,errors(mid)))

def measure():
    kart = 1.41
    widths = []
    for t,n,l,r,a,b,y,h,top in passes:
        widths.append(kart*(r-l)/(b-a))
        print(t, 'rail span, bumper px, width m, hoop-based m, rail height m:',
              r-l,b-a,round(widths[-1],2),round(1.09*(r-l)/(y-h),2),
              round(kart*(y-top)/(b-a),2) if top else '-')
    stripe = median(widths[1:3])
    height = stripe/median(calibrate(t)[0] for t in checks)
    for t in checks:
        print('paint W/H, slope adjustment, max residual in cells',t,calibrate(t))
    for t,(a,b) in panels.items():
        project = ground(rails[t])
        print('red run length',t,(project(b)[1]-project(a)[1])*height)
    print('stripe, pit, camera height',stripe,median(widths[3:]),height)
    for t,p in sorted(rails.items()):
        print(t,p[0],round(estimate(p)*height,2))
    return stripe,height

def sensitivity():
    # Share optics across the lap and perturb camera roll per frame. Rescale
    # each trial with the stripe only, never the pit or the simulator.
    rng = random.Random(94)
    values = defaultdict(list)
    for _ in range(2000):
        f,k = rng.uniform(360,550),rng.uniform(0,.2)
        groups = defaultdict(list)
        scale = rng.uniform(.95,1.05)
        stripe = rng.choice(passes[1:3])
        _,_,l,r,a,b,*_ = stripe
        metres = scale*1.41*(r-l+rng.uniform(-16,16))/(b-a+rng.uniform(-6,6))
        for name,s,*points in rails.values():
            noisy = [tuple(x+rng.uniform(-2,2) for x in p) for p in points]
            groups[name].append(estimate((name,s,*noisy),f,k,rng.uniform(-.04,.04)))
        # Alternate stripe views and perturb calibrated roll for imperfect spacing.
        t = rng.choice(list(checks))
        h = metres/estimate(paint_rails[t],f,k,calibrate(t,f,k)[1]+rng.uniform(-.015,.015))
        for name,group in groups.items():
            values[name].append(h*median(group))
    return {n:(sorted(v)[100],sorted(v)[1899]) for n,v in values.items()}

def review(stripe,height):
    import json
    import csv
    samples = []
    def frame(t,view,label,lines,detail):
        x,y,w,h,new = view
        samples.append(dict(time=t,view=[x,y,w,h,new,round(h*new/w/2)*2],
                            label=label,lines=lines,detail=detail))
    for t,n,l,r,a,b,y,h,top in passes:
        lines = [[l,y,r,y], [a,y-16,b,y-16],[(a+b)/2,h,(a+b)/2,y]]
        if top:
            lines.append([r,top,r,y])
        elif t==117.20:
            lines[0] = [325,157,948,168]
        elif t==118.20:
            lines[0] = [153,162,770,170]
        else:
            lines[0] = [402,154,1025,170]
        frame(t,front if top else rear,('Pit straight' if top else 'Finish')+f' · #{n}',
              lines,f'{r-l} px clear / {b-a} px bumper × 1.41 ≈ {1.41*(r-l)/(b-a):.2f} m. Hoop span {y-h} px.'
              + (' Occluded edges, excluded.' if t==116.85 else ''))
    frame(171.35,(860,820,470,330,470),'Driver · #23',
          [[58,270,410,270],[205,89,277,89],[174,151,295,151],[234,25,234,311]],
          'Bumper 352 px · helmet ≈72 px · jacket ≈121 px · hoop to floor 286 px. Different depths.')
    for t,(y,h,points) in checks.items():
        frame(t,(140,y,1300,h,1300),'Paint · far row',[[x,v,x,v] for x,v in points],
              'Nine dark centres with eight white gaps. Two rows. Ends partly obscured.')
    for t,(_,_,a,b,c,d) in paint_rails.items():
        frame(t,pov,'Scale tie',[[*a,*b],[*c,*d]],'Rail bases in the same frame as the paint centres.')
    bands = sensitivity()
    groups = defaultdict(list)
    for t,p in sorted(rails.items()):
        name,_,a,b,c,d = p
        w = estimate(p)*height
        groups[name].append(w)
        lines = [[*a,*b],[*c,*d]]
        if t in panels:
            lines.append([*panels[t][0],*panels[t][1]])
        frame(t,pov,name,lines,f'Rail shoes · {estimate(p):.2f} camera heights · conditional width {w:.2f} m')
    with (folder/'widths.csv').open('w') as f:
        out = csv.writer(f,lineterminator='\n')
        out.writerow(['station','onboard_frames','nominal_m','scenario_p05_m','scenario_p95_m','scale'])
        for name,group in groups.items():
            out.writerow([name,len(group),*(round(x,2) for x in (median(group),*bands[name])),
                          'relative'])
    for sample in samples:
        sample['clip'] = int(sample['time'] < 100)
    sources = ['../'+next(root.glob('*'+key+'*mp4')).name for key in ['GMxOAsQKDW4','GArVBENdIOk']]
    template = Path(__file__).with_suffix('.html').read_text()
    (root/'dist').mkdir(exist_ok=True)
    (root/'dist/Canberra measurements.html').write_text(template.replace('/*DATA*/',json.dumps([samples,sources])))

if __name__ == '__main__':
    review(*measure())
