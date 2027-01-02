"""Bake ScadBox's coloured triangular OBJ into the indexed mesh used by Apex."""
import math
import struct
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parents[1]
models = root / "Models/PortElliot"
resources = root / "Sources/Apex"
paddock_parts = ("ElectricDrive", "RentalEngine", "SprintEngine", "RT8Guard", "BarrierTyre", "Extinguisher", "ScissorLift")


def subtract(a, b):
    return tuple(x - y for x, y in zip(a, b))


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1]*b[2] - a[2]*b[1], a[2]*b[0] - a[0]*b[2], a[0]*b[1] - a[1]*b[0])


def unit(v):
    length = math.sqrt(dot(v, v))
    return tuple(x / length for x in v)


def materials(path):
    palette = {}
    for line in path.read_text().splitlines():
        fields = line.split()
        if fields[:1] == ["newmtl"]:
            name = fields[1]
        if fields[:1] == ["Kd"]:
            rgb = tuple(round(float(x) * 255) for x in fields[1:])
            # ScadBox writes diffuse RGB. Supply the game's surface finishes here.
            gloss = {(183, 193, 194): 210, (38, 40, 42): 55, (233, 230, 210): 30}.get(rgb, 98)
            palette[name] = (*rgb, gloss)
    return palette


def bake(source):
    points, faces, neighbours = [], [], defaultdict(list)
    for line in source.read_text().splitlines():
        fields = line.split()
        if not fields or fields[0].startswith("#"):
            continue
        if fields[0] == "mtllib":
            palette = materials(source.with_name(fields[1]))
        elif fields[0] == "usemtl":
            tint = palette[fields[1]]
        elif fields[0] == "v":
            points.append(tuple(map(float, fields[1:])))
        elif fields[0] == "f":
            if len(fields) != 4:
                raise ValueError("Expected a triangular ScadBox OBJ face")
            ids = [int(field.split("/")[0]) - 1 for field in fields[1:]]
            a, b, c = (points[i] for i in ids)
            normal = cross(subtract(b, a), subtract(c, a))
            if dot(normal, normal) < 1e-14:
                continue
            normal = unit(normal)
            faces.append((ids, tint, normal))
            for j, idx in enumerate(ids):
                # Corner angles keep long and skinny triangles from biasing the shading.
                u = unit(subtract(points[ids[j-1]], points[idx]))
                v = unit(subtract(points[ids[(j+1)%3]], points[idx]))
                angle = math.acos(min(1, max(-1, dot(u, v))))
                neighbours[idx, tint].append((normal, angle))

    vertices, indices = {}, []
    crease = math.cos(math.radians(50))
    for ids, tint, normal in faces:
        for idx in ids:
            smooth = [0., 0., 0.]
            for other, weight in neighbours[idx, tint]:
                if dot(normal, other) >= crease:
                    for axis in range(3):
                        smooth[axis] += other[axis] * weight
            n = unit(smooth) if dot(smooth, smooth) > 1e-16 else normal
            position = [round(x * 10) for x in points[idx]]  # tenths of a millimetre
            lighting = [round(x * 127) for x in n]
            vertex = struct.pack("<3h3b4B", *position, *lighting, *tint)
            indices.append(vertices.setdefault(vertex, len(vertices)))

    if not indices or len(vertices) > 65536:
        raise ValueError(f"{source.name} must fit a nonempty 16-bit indexed mesh")
    header = struct.pack("<4sII", b"AKM1", len(vertices), len(indices))
    return header + b"".join(vertices) + struct.pack(f"<{len(indices)}H", *indices)


if __name__ == "__main__":
    paths = [(models / "HireKart.obj", resources / "Baked/HireKart.mesh")]
    paths.extend((models / "Paddock" / f"{name}.obj", resources / "Paddock" / f"{name}.mesh")
                 for name in paddock_parts)
    for source, output in paths:
        data = bake(source)
        if not output.exists() or output.read_bytes() != data:
            output.parent.mkdir(parents=True, exist_ok=True)
            output.write_bytes(data)
