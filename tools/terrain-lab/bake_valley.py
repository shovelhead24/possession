"""Bake the weathered Tatra valley: real elevation for the big shapes, the
landform_detail gullies for what the 25 m source lacks, one track on the floor.

    python tools/terrain-lab/bake_valley.py <elevation folder> <output folder>

The elevation folder is only read. Output is height.r16 on the game's 8 m
lattice, ground.png (slope along arc and lateral, track,
gully floor to spur) and valley.json, which
also lists every tree and boulder. Heights are metres in the home ground's frame.
`weather` mirrors game/world/landform_detail.gd: change both together.
"""
import heapq, json, sys
from pathlib import Path
import numpy as np
from PIL import Image

STEP = 8
ARC = (33600, 42400)
LATERAL = (3800, 15200)
SOURCE, PIXEL, AT = "tatra_spruce", (1890, 1690), (38000, 10000)
FLOOR = 1010.0          # source height of the valley mouth, set to MOUTH here
MOUTH = 25.0            # above the home ground's origin, clear of the backdrop
CORE = (35600, 40400, 5800, 13700)  # full mountain shape inside this box
FADE = (2000.0, 1500.0) # arc, lateral width of the outer flanks
REGION = dict(cell=400.0, octaves=4, side=0.85, gain=0.8, cap=0.60, low=0.05, high=0.32)
TRACK_FROM, TRACK_TO = (37900, 15000), (37900, 6900)
HALF_WIDTH, SHOULDER = 7.0, 34.0
LANE = 8.0              # half width kept clear of anything solid
TREE_LINE, TREES = 640.0, 0.42

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def cubic(t):
    return [((-t + 2) * t - 1) * t / 2, ((3 * t - 5) * t * t + 2) / 2, ((-3 * t + 4) * t + 1) * t / 2, (t - 1) * t * t / 2]

def linear(t):
    return [0 * t, 1 - t, t, 0 * t]

def elevation(folder, name, pixel, at, arcs, laterals, kernel):
    meta = json.loads((folder / f"{name}.json").read_text())
    raw = np.memmap(folder / f"{name}.r16", "<u2", "r", shape=(meta["h"], meta["w"]))
    x = pixel[0] + (arcs - at[0]) / meta["m_per_px"]
    y = pixel[1] - (laterals - at[1]) / meta["m_per_px"]
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    assert ix.min() > 0 and iy.min() > 0 and ix.max() + 2 < meta["w"] and iy.max() + 2 < meta["h"]
    wx, wy = kernel(x - ix), kernel(y - iy)
    rows = np.unique(np.concatenate([iy + k for k in (-1, 0, 1, 2)]))
    across = {r: sum(raw[r, ix + k - 1].astype(float) * wx[k] for k in range(4)) for r in rows}
    return np.array([sum(across[iy[j] + k - 1] * wy[k][j] for k in range(4)) for j in range(len(y))]) / meta["h_scale"]

def hashed(x, z, octave):
    h = (x * 374761393 + z * 668265263 + octave * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1103515245) & 0xFFFFFFFF
    return h ^ (h >> 16)

def weather(base, arcs, laterals, strength, cell, octaves, side, gain, cap, low, high):
    gz, gx = np.gradient(base, STEP)
    slope = np.hypot(gx, gz)
    depth = side * np.minimum(slope, cap) * smooth(low, high, slope) * strength
    x, z = np.meshgrid(arcs, laterals)
    height, weight, spur, parts = np.zeros_like(base), 1.0, 0, 0
    for octave in range(octaves):
        steep = np.maximum(np.hypot(gx, gz), 1e-6)
        sx, sz = -gz / steep, gx / steep
        px, pz = x / cell, z / cell
        ix, iz = np.floor(px).astype(np.int64), np.floor(pz).astype(np.int64)
        c = s = total = 0
        for dz in (-1, 0, 1):
            for dx in (-1, 0, 1):
                h = hashed(ix + dx, iz + dz, octave)
                ox = px - ix - dx - (0.3 + 0.4 * (h & 0xFFFF) / 65535)
                oz = pz - iz - dz - (0.3 + 0.4 * ((h >> 16) & 0xFFFF) / 65535)
                w = np.maximum(1 - ox * ox - oz * oz, 0) ** 2
                phase = 2 * np.pi * 1.5 * (ox * sx + oz * sz)
                c, s, total = c + np.cos(phase) * w, s + np.sin(phase) * w, total + w
        c, s = c / total, s / total
        size = np.maximum(np.hypot(c, s), 0.4)
        c, s = c / size, s / size
        height += depth * weight * cell / (3 * np.pi) * c
        spur, parts = spur + c * weight, parts + weight
        bend = -depth * weight * s * 0.5
        gx, gz = gx + bend * sx, gz + bend * sz
        weight *= gain
        cell /= 2
    return height, spur / parts * smooth(low, high, slope)

def cheapest(ground, start, goal, step):
    """Least steep way over a coarse grid, as (row, column) steps."""
    gz, gx = np.gradient(ground, step)
    side = np.hypot(gx, gz)
    best, came, queue = {start: 0.0}, {}, [(0.0, start)]
    while queue:
        cost, at = heapq.heappop(queue)
        if at == goal: break
        if cost > best[at]: continue
        for dz in (-1, 0, 1):
            for dx in (-1, 0, 1):
                n = (at[0] + dz, at[1] + dx)
                if n == at or not (0 <= n[0] < ground.shape[0] and 0 <= n[1] < ground.shape[1]): continue
                run = step * np.hypot(dz, dx)
                climb = abs(ground[n] - ground[at]) / run
                price = cost + run * (1 + (climb / 0.07) ** 2 + (side[n] / 0.16) ** 2)
                if price < best.get(n, np.inf):
                    best[n], came[n] = price, at
                    heapq.heappush(queue, (price, n))
    path = [goal]
    while path[-1] != start: path.append(came[path[-1]])
    return path[::-1]

def running(values, n):
    pad = np.concatenate([[values[0]] * n, values, [values[-1]] * n])
    return np.convolve(pad, np.ones(2 * n + 1) / (2 * n + 1), "valid")

def scenery(height, arcs, laterals, line):
    """Trees and boulders near the track. Seeded, so a rebake repeats them."""
    rng = np.random.default_rng(20261223)
    gz, gx = np.gradient(height, STEP)
    slope = np.hypot(gx, gz)
    def look(grid, p):
        return grid[np.clip(((p[:, 1] - LATERAL[0]) / STEP).round().astype(int), 0, grid.shape[0] - 1), np.clip(((p[:, 0] - ARC[0]) / STEP).round().astype(int), 0, grid.shape[1] - 1)]
    def away(p):
        return np.concatenate([np.hypot(part[:, None, 0] - line[None, :, 0], part[:, None, 1] - line[None, :, 1]).min(1) for part in np.array_split(p, 60)])
    # Boulders: beside the track for cover, and thinly on the slopes above.
    rocks = []
    def add(p, radius, clear):
        if clear < LANE + radius or look(slope, p[None])[0] > 0.75: return False
        for q in rocks:
            if np.hypot(p[0] - q[0], p[1] - q[1]) < (radius + q[2]) * 0.8: return False
        rocks.append([p[0], p[1], radius, rng.uniform(0, 2 * np.pi), int(rng.integers(4)), rng.uniform(0.2, 0.4)])
        return True
    def group(p, radius):
        if not add(p, radius, away(p[None].repeat(60, 0))[0]): return
        for _ in range(int(rng.integers(3))):
            turn, small = rng.uniform(0, 2 * np.pi), radius * rng.uniform(0.35, 0.6)
            q = p + np.array([np.cos(turn), np.sin(turn)]) * (radius + small) * 0.95
            add(q, small, away(q[None].repeat(60, 0))[0])
    for i in range(60, len(line) - 8, 5):
        way = line[i + 4] - line[i]
        way = np.array([way[1], -way[0]]) / np.hypot(*way)
        for side in (-1, 1):
            if rng.random() < 0.6: group(line[i] + way * side * rng.uniform(13, 42), rng.uniform(1.6, 3.0))
    for _ in range(160):
        group(line[rng.integers(60, len(line))] + rng.uniform(-260, 260, 2), rng.uniform(1.2, 4.2))
    # Trees: spruce forest that opens into meadows and thins to a tree line.
    x, z = np.meshgrid(np.arange(line[:, 0].min() - 520, line[:, 0].max() + 520, 13.0), np.arange(line[:, 1].min(), line[:, 1].max(), 13.0))
    p = np.stack([x.ravel(), z.ravel()], 1) + rng.uniform(-5, 5, (x.size, 2))
    gap = away(p)
    def field(cell):
        n = rng.uniform(-1, 1, (int(12000 / cell) + 3, int(9000 / cell) + 3))
        u, v = (p[:, 0] - ARC[0]) / cell, (p[:, 1] - LATERAL[0]) / cell
        i, j = u.astype(int), v.astype(int)
        u, v = smooth(0, 1, u - i), smooth(0, 1, v - j)
        return (n[j, i] * (1 - u) + n[j, i + 1] * u) * (1 - v) + (n[j + 1, i] * (1 - u) + n[j + 1, i + 1] * u) * v
    density = smooth(-0.15, 0.35, field(230.0) + 0.5 * field(90.0)) * smooth(TREE_LINE + 60, TREE_LINE - 140, look(height, p)) \
        * smooth(0.95, 0.6, look(slope, p)) * smooth(520, 320, gap) * TREES
    keep = (rng.random(len(p)) < density) & (gap > LANE + 3)
    trees = []
    stones = np.array([[r[0], r[1], r[2]] for r in rocks])
    for q in p[keep]:
        if (np.hypot(stones[:, 0] - q[0], stones[:, 1] - q[1]) < stones[:, 2] + 1.5).any(): continue
        trees.append([q[0], q[1], rng.uniform(1.0, 2.3), rng.uniform(0, 2 * np.pi), rng.random()])
    tidy = lambda rows: [[round(float(v), 2) for v in row] for row in rows]
    return tidy(trees), tidy(rocks)

def main():
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    arcs, laterals = np.arange(ARC[0], ARC[1] + 1, STEP, float), np.arange(LATERAL[0], LATERAL[1] + 1, STEP, float)
    meta = json.loads((folder / "millstreet.json").read_text())
    camera = meta["camera_px"]
    zero = np.memmap(folder / "millstreet.r16", "<u2", "r", shape=(meta["h"], meta["w"]))[camera[1], camera[0]] / meta["h_scale"]
    home = elevation(folder, "millstreet", camera, (0, 0), arcs, laterals, linear) - zero
    peaks = elevation(folder, SOURCE, PIXEL, AT, arcs, laterals, cubic) - FLOOR + MOUTH
    inside = np.minimum(smooth(CORE[0] - FADE[0], CORE[0], arcs), smooth(CORE[1] + FADE[0], CORE[1], arcs))[None, :] \
        * np.minimum(smooth(CORE[2] - FADE[1], CORE[2], laterals), smooth(CORE[3] + FADE[1], CORE[3], laterals))[:, None]
    base = home + inside * (peaks - home)
    # Track on a 24 m grid, then smoothed in plan and in height.
    k = 3
    coarse = base[::k, ::k]
    cell = lambda p: (round((p[1] - LATERAL[0]) / STEP / k), round((p[0] - ARC[0]) / STEP / k))
    goal = TRACK_TO
    path = np.array(cheapest(coarse, cell(TRACK_FROM), cell(goal), STEP * k), float) * STEP * k
    line = np.stack([running(path[:, 1], 6) + ARC[0], running(path[:, 0], 6) + LATERAL[0]], 1)
    far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    even = np.arange(0, far[-1], 8.0)
    line = np.stack([np.interp(even, far, line[:, i]) for i in (0, 1)], 1)
    def at(grid, p):
        x, z = (p[:, 0] - ARC[0]) / STEP, (p[:, 1] - LATERAL[0]) / STEP
        i, j = np.minimum(x.astype(int), grid.shape[1] - 2), np.minimum(z.astype(int), grid.shape[0] - 2)
        u, v = x - i, z - j
        return (grid[j, i] * (1 - u) + grid[j, i + 1] * u) * (1 - v) + (grid[j + 1, i] * (1 - u) + grid[j + 1, i + 1] * u) * v
    level = running(running(at(base, line), 9), 9)
    distance, bed = np.full(base.shape, 1e9), np.zeros(base.shape)
    reach = 220
    for p, h in zip(line, level):
        x0, z0 = int((p[0] - ARC[0] - reach) / STEP), int((p[1] - LATERAL[0] - reach) / STEP)
        area = (slice(max(z0, 0), z0 + 2 * reach // STEP + 2), slice(max(x0, 0), x0 + 2 * reach // STEP + 2))
        d = np.hypot(arcs[area[1]][None, :] - p[0], laterals[area[0]][:, None] - p[1])
        near = d < distance[area]
        distance[area] = np.where(near, d, distance[area])
        bed[area] = np.where(near, h, bed[area])
    rim = np.minimum(np.minimum(arcs - ARC[0], ARC[1] - arcs)[None, :], np.minimum(laterals - LATERAL[0], LATERAL[1] - laterals)[:, None])
    gullies, spur = weather(base, arcs, laterals, smooth(20.0, 200.0, distance) * smooth(0.0, 500.0, rim), **REGION)
    height = base + gullies
    on_track = 1 - smooth(HALF_WIDTH, SHOULDER, distance)
    height += on_track * (bed - height)
    low, scale = float(np.floor(height.min())), 30.0
    packed = np.round((height - low) * scale)
    assert packed.max() < 65536
    out.mkdir(parents=True, exist_ok=True)
    packed.astype("<u2").tofile(out / "height.r16")
    gz, gx = np.gradient(height, STEP)
    size = np.sqrt(gx * gx + gz * gz + 1)
    dirt = 1 - smooth(0.0, 12.0, distance)
    ground = np.stack([-gx / size * 0.5 + 0.5, -gz / size * 0.5 + 0.5, dirt, spur * 0.5 + 0.5], -1)
    Image.fromarray(np.round(ground * 255).astype("u1")).save(out / "ground.png", optimize=True)
    trees, rocks = scenery(height, arcs, laterals, line)
    info = dict(arc=ARC[0], lateral=LATERAL[0], step=STEP, columns=len(arcs), rows=len(laterals), low=low, scale=scale,
        source="Terrarium elevation tiles, High Tatras", track=[[round(float(a), 1), round(float(b), 1)] for a, b in line[::3]],
        trees=trees, rocks=rocks)
    (out / "valley.json").write_text(json.dumps(info) + "\n", newline="\n")
    grade = np.degrees(np.arctan(np.abs(np.diff(level)) / 8))
    print(f"trees {len(trees)}, rocks {len(rocks)}, heights {height.min():.0f} to {height.max():.0f}, track {even[-1]:.0f} m, climbs {level[0]:.0f} to {level[-1]:.0f} m, steepest {grade.max():.1f} deg, 95% under {np.percentile(grade, 95):.1f}")

if __name__ == "__main__": main()
