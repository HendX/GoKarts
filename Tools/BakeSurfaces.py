"""Bake seamless albedo and relief for the Metal and software renderers.

RGBA stores neutral albedo variation, two signed surface slopes and roughness.
All slices use the same origin, row order and dimensions.
"""
import math
import random
from pathlib import Path

SIZE = 256
LAYERS = ("concrete", "asphalt", "rubber", "precast", "grass", "sand", "alloy", "oxide")


def bake(material, index):
    rng = random.Random(314159 + 97 * index)
    n = SIZE
    height = [0.] * (n*n)
    tone = [0.] * (n*n)
    for cells, amplitude in ((4,.34), (11,.18), (27,.11), (61,.085)):
        grid = [[rng.uniform(-1, 1) for _ in range(cells)] for _ in range(cells)]
        for y in range(n):
            ty = y*cells/n
            iy = int(ty)
            v = ty-iy
            v *= v*(3-2*v)
            row, after = grid[iy], grid[(iy+1)%cells]
            for x in range(n):
                tx = x*cells/n
                ix = int(tx)
                u = tx-ix
                u *= u*(3-2*u)
                j = (ix+1)%cells
                value = (row[ix]*(1-u)+row[j]*u)*(1-v) + (after[ix]*(1-u)+after[j]*u)*v
                tone[y*n+x] += value*amplitude
                height[y*n+x] += value*amplitude

    # Exposed stone chips, entrained air, rubber transfer, fibres and sand grains.
    # Ellipses tile across both boundaries. Direction and scale vary by surface.
    count, long, short, relief, grain, roughness = {
        "concrete": (9000, 1.55, 1.35, .29, .065, .42),
        "asphalt": (16500, 2.1, 1.55, .82, .11, .80),
        "rubber": (3400, 5.5, .82, .27, .08, .71),
        "precast": (2100, 1.7, 1.22, .36, .045, .65),
        "grass": (13000, 4.5, 1.05, .65, .11, .91),
        "sand": (11500, 1.35, 1.12, .35, .10, .87),
        "alloy": (1600, 8.5, .62, .12, .025, .24),
        "oxide": (5500, 2.4, 1.6, .61, .095, .88)
    }[material]
    for _ in range(count):
        cx, cy = rng.random()*n, rng.random()*n
        r = long*rng.uniform(.28,1.15)
        s = short*rng.uniform(.42,1.02)
        a = rng.gauss(0,.16) if material in ("rubber", "alloy") else rng.random()*math.tau
        ca, sa = math.cos(a), math.sin(a)
        tint = rng.uniform(-.46,.55)
        if material in ("rubber","precast"):
            tint = rng.uniform(-.49,.19)
        peak = relief*(.4+rng.random()*.6)*(-1 if material=="precast" or tint<-.25 else 1)
        box = math.ceil(max(r,s))
        for y in range(int(cy)-box,int(cy)+box+1):
            for x in range(int(cx)-box,int(cx)+box+1):
                dx,dy=x-cx,y-cy
                q=((dx*ca+dy*sa)/r)**2+((dy*ca-dx*sa)/s)**2
                if q>=1:
                    continue
                i=(y%n)*n+(x%n)
                height[i] += (1-q)*peak
                tone[i] += math.sqrt(1-q)*tint
    data = bytearray()
    def byte(x):
        return int(max(0,min(255,round(x))))
    for y in range(n):
        for x in range(n):
            i=y*n+x
            dx=height[y*n+(x+1)%n]-height[y*n+(x-1)%n]
            dy=height[((y+1)%n)*n+x]-height[((y-1)%n)*n+x]
            data.extend((byte(128+110*(tone[i]+rng.uniform(-grain,grain))),
                         byte(128+94*dx),byte(128+94*dy),byte(255*(roughness+tone[i]*.13))))
    return data


if __name__ == "__main__":
    target = Path(__file__).resolve().parents[1]/"Sources/Apex/Baked/Surfaces.rgba"
    target.write_bytes(b"".join(bake(material,i) for i,material in enumerate(LAYERS)))
