"""How low clouds go round the mountains.

  python -B tools/terrain-lab/cloud_flow.py <heights> [picture.png]

<heights> comes from game/benchmarks/dump_cloud_heights.gd. Solves steady wind
round high ground on a flat map: air keeps to lines that never cross and cannot
enter a mountain. A cloud is known by the line it starts on, so the shader only
looks up how far that line has been pushed aside where the cloud is now.
Writes game/assets/terrain/cloud-flow.bin: half floats, two per 160 m cell, the
push to the side in metres and the smoothed ground height to rise over.
"""
import sys
from pathlib import Path
import numpy as np

COLUMNS, ROWS, STEP = 580, 476, 80.0
START = (2000.0, -21600.0)
SOLID = (700.0, 1150.0)      # ground from here to here turns from open air to wall
TOWER = (25000.0, 0.0, 900.0)  # arc, lateral, radius kept clear
OUT = Path(__file__).parents[2] / 'game/assets/terrain/cloud-flow.bin'

def blur(a, cells):
    kernel = np.exp(-.5 * (np.arange(-3 * cells, 3 * cells + 1) / cells) ** 2)
    kernel /= kernel.sum()
    for axis in (0, 1):
        pad = [(0, 0), (0, 0)]; pad[axis] = (len(kernel) // 2,) * 2
        a = np.apply_along_axis(np.convolve, axis, np.pad(a, pad, 'edge'), kernel, 'valid')
    return a

def main():
    fine = np.fromfile(sys.argv[1], '<f4').reshape(ROWS, COLUMNS)
    fine = np.nan_to_num(fine, nan=0.0)
    ground = fine.reshape(ROWS // 2, 2, COLUMNS // 2, 2).max((1, 3))
    smooth = blur(ground, 2)
    t = np.clip((blur(ground, 1) - SOLID[0]) / (SOLID[1] - SOLID[0]), 0, 1)
    wall = 1 + 80 * t * t * (3 - 2 * t)
    # The one tower that stands among these mountains, with half a cloud of room.
    u = START[0] + STEP * .5 + np.arange(COLUMNS // 2) * STEP * 2
    v = START[1] + STEP * .5 + np.arange(ROWS // 2) * STEP * 2
    wind = np.array((1, .3)) / np.hypot(1, .3)
    away = np.hypot(u[None] - TOWER[0] * wind[0] - TOWER[1] * wind[1], v[:, None] + TOWER[0] * wind[1] - TOWER[1] * wind[0])
    wall += 400 * np.clip((TOWER[2] + 160 - away) / 160, 0, 1)
    side = START[1] + STEP * .5 + np.arange(ROWS // 2) * STEP * 2
    lines = np.repeat(side[:, None], COLUMNS // 2, 1)
    # Red-black relaxation of div(wall * grad(lines)) = 0 with open edges.
    ew = .5 * (wall[1:-1, 1:] + wall[1:-1, :-1]); ns = .5 * (wall[1:, 1:-1] + wall[:-1, 1:-1])
    total = ew[:, 1:] + ew[:, :-1] + ns[1:] + ns[:-1]
    y, x = np.indices(total.shape); odd = (x + y) % 2 == 1
    for step in range(9000):
        worst = 0.0
        for half in (odd, ~odd):
            now = lines[1:-1, 1:-1]
            want = (ew[:, 1:] * lines[1:-1, 2:] + ew[:, :-1] * lines[1:-1, :-2]
                    + ns[1:] * lines[2:, 1:-1] + ns[:-1] * lines[:-2, 1:-1]) / total
            change = np.where(half, 1.95 * (want - now), 0)
            now += change; worst = max(worst, np.abs(change).max())
        if worst < .02: break
    print('steps', step + 1, 'last change', round(float(worst), 3))
    push = np.empty_like(lines)
    for i in range(lines.shape[1]):
        rising = np.maximum.accumulate(lines[:, i]) + np.arange(len(side)) * 1e-3
        push[:, i] = np.interp(side, rising, side) - side
    print('furthest push', round(float(np.abs(push).max())), 'm')
    at = np.arange(len(side))
    before = after = 0
    for i in range(push.shape[1]):
        row = np.clip((side + push[:, i] - side[0]) / (STEP * 2), 0, len(side) - 1).round().astype(int)
        before += (ground[at, i] > 1000).sum(); after += (ground[row, i] > 1000).sum()
    print('clouds over ground above 1000 m: %.2f%% before, %.2f%% after' % (100 * before / push.size, 100 * after / push.size))
    np.stack([push, smooth], -1).astype('<f2').tofile(OUT)
    if len(sys.argv) > 2:
        from PIL import Image, ImageDraw
        picture = Image.fromarray(np.uint8(np.clip(ground / 1700, 0, 1) * 255)).convert('RGB').resize((1160, 952))
        draw = ImageDraw.Draw(picture)
        for j in range(0, len(side), 4):
            draw.line([(i * 4 + 2, (side[j] + push[j, i] - side[0]) / 160 * 4 + 2) for i in range(push.shape[1])], fill=(90, 200, 255))
        picture.save(sys.argv[2])

main()
