"""Validate the fixed-camera, 960x540 bottom-up rival captures from Playable."""
from pathlib import Path
import sys

root = Path(sys.argv[1])
frames = [(root / f"frame-{i}.rgba").read_bytes() for i in range(700, 704)]
if any(len(frame) != 960 * 540 * 4 for frame in frames):
    raise SystemExit("Incomplete rival capture")
if frames[0] != frames[3]:
    raise SystemExit("Neutral head pose did not reproduce after two glances")

# Include a margin around the projected helmet for edge coverage and bloom.
# The steering, lighting, camera and rest of the kart must remain stationary.
for a, b in ((0, 1), (0, 2), (1, 2)):
    left, right = frames[a], frames[b]
    changed = outside = 0
    for offset in range(0, len(left), 4):
        if left[offset:offset+3] == right[offset:offset+3]:
            continue
        y, x = divmod(offset // 4, 960)
        if 450 <= x <= 540 and 345 <= y <= 430:
            changed += 1
        else:
            outside += 1
    print(f"Rival poses {a}/{b}: {changed} changed helmet pixels, {outside} outside")
    if changed < 250 or outside > 32:
        raise SystemExit("Rival glance missing or unrelated geometry moved")
