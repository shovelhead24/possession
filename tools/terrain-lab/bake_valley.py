"""Bake a weathered mountain valley: real elevation for the big shapes, the
landform_detail gullies for what the 25 m source lacks, one track on the floor.

    python tools/terrain-lab/bake_valley.py <elevation folder> <output folder> [tatra | dolomites]

The elevation folder is only read. Output is height.r16 on the game's 8 m
lattice, ground.png (slope along arc and lateral, track,
gully floor to spur; track also covers river and lake beds) and valley.json,
which also lists the river, the lakes and every tree and boulder. Heights are metres in the home ground's frame.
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
# Water: a tarn at the head, a river beside the track, a lake at the mouth.
TARN, LAKE = 75.0, 190.0        # mean radius
RIVER_GAP = 48.0                # least distance between river and track
RIVER, BANK, VALE = 5.0, 13.0, 40.0  # half widths: bed, bank top, blend to ground
RIVER_DEPTH, LAKE_DEPTH = 1.3, 3.5
BANK_LIFT = 0.8         # bank top above the water
# Where each lake may lie: arcs, laterals, radius, how strongly low ground is
# preferred to flat ground, and which share of its shore may lie below its level
# before banking up, metres to sink it. The first is upstream.
LAKES = ((-1e9, 1e9, 6700, 7900, TARN, 0, 25, 0), (-1e9, 1e9, 13900, 14700, LAKE, 0, 25, 0))
TREE_ENDS = 0           # metres of forest past the two ends of the track
PAD = None              # level ground for a tower: arc, lateral, turn, half sizes, margin
LEDGES = 0.0            # how strongly steep rock steps into horizontal ledges
VIA = ()                # places the track must pass
NAME = "High Tatras"

# The Ansiei valley under the Marmarole and Sorapiss, 11 km from the Tre Cime,
# with the nearest great tower standing on its floor.
SITES = dict(tatra={}, dolomites=dict(
    ARC=(20600, 29400), LATERAL=(-5600, 5600), SOURCE="dolomites", PIXEL=(1692, 2172), AT=(25000, 0),
    FLOOR=1190.0, CORE=(22600, 27400, -4100, 4100),
    REGION=dict(cell=400.0, octaves=4, side=0.7, gain=0.8, cap=0.60, low=0.12, high=0.45),
    TRACK_FROM=(29000, 2300), TRACK_TO=(21000, 1500), VIA=((25000, 950),),
    LAKES=((22200, 24000, -200, 3200, TARN, 0, 25, 0), (26400, 28500, 1100, 3600, 120.0, 1.5, 3, 7)),
    BANK=16.0, BANK_LIFT=1.4, RIVER_DEPTH=1.8, TREE_LINE=830.0, TREE_ENDS=520, PAD=(25000, 0, 0.3, 720, 560, 420), LEDGES=0.75,
    NAME="Dolomites, Ansiei valley"))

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

BLOCKED = 5e3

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
                if n == at or not (0 <= n[0] < ground.shape[0] and 0 <= n[1] < ground.shape[1]) or ground[n] > BLOCKED: continue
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
    x, z = np.meshgrid(np.arange(line[:, 0].min() - 520, line[:, 0].max() + 520, 13.0), np.arange(line[:, 1].min() - TREE_ENDS, line[:, 1].max() + TREE_ENDS, 13.0))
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
    if PAD: density = density * (beside_pad(p[:, 0], p[:, 1]) > 25) * (np.minimum(p[:, 0] - ARC[0], ARC[1] - p[:, 0]) > 200)
    keep = (rng.random(len(p)) < density) & (gap > LANE + 3)
    trees = []
    stones = np.array([[r[0], r[1], r[2]] for r in rocks])
    for q in p[keep]:
        if (np.hypot(stones[:, 0] - q[0], stones[:, 1] - q[1]) < stones[:, 2] + 1.5).any(): continue
        trees.append([q[0], q[1], rng.uniform(1.0, 2.3), rng.uniform(0, 2 * np.pi), rng.random()])
    tidy = lambda rows: [[round(float(v), 2) for v in row] for row in rows]
    return tidy(trees), tidy(rocks)

def shore(centre, radius):
    """Radius of a lake's edge by direction, uneven so it does not look drawn."""
    rng = np.random.default_rng(int(centre[0]))
    turns = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    wave = sum(rng.uniform(0.05, 0.13) / k ** 0.5 * np.cos(k * turns + rng.uniform(0, 6.28)) for k in (2, 3, 4, 5))
    return radius * (1 + wave)

def add_water(height, base, distance, arcs, laterals, line):
    """Carve the lakes and the river. Returns heights, water cover and the data
    the game draws them from. River levels only ever fall downstream."""
    x, z = np.meshgrid(arcs, laterals)
    lakes, cover = [], np.zeros(base.shape)
    for low_x, high_x, low_z, high_z, radius, sink, share, deeper in LAKES:
        room = (laterals > low_z) & (laterals < high_z)
        k = int(radius / STEP)
        # Flattest place with room beside the track.
        spread = np.full(base.shape, np.inf)
        for j in np.flatnonzero(room)[::3]:
            for i in range(k + 1, base.shape[1] - k - 1, 3):
                if low_x < arcs[i] < high_x and radius * 1.35 + 30 < distance[j, i] < radius * 1.35 + 260 and (not PAD or beside_pad(arcs[i], laterals[j]) > radius * 1.35 + 60):
                    spread[j, i] = np.ptp(base[j - k:j + k + 1:4, i - k:i + k + 1:4]) + distance[j, i] * 0.02 + base[j, i] * sink
        j, i = np.unravel_index(spread.argmin(), spread.shape)
        centre, edge = np.array([arcs[i], laterals[j]]), None
        edge = shore(centre, radius)
        away = np.hypot(x - centre[0], z - centre[1])
        turn = np.mod(np.arctan2(z - centre[1], x - centre[0]), 2 * np.pi) / (2 * np.pi) * 48
        rim = np.interp(turn, np.arange(49), np.append(edge, edge[0]))
        ring = np.abs(away - rim) < 14
        level = float(np.percentile(height[ring], share)) - 0.8 - deeper
        inside = 1 - smooth(0.0, 1.0, away / rim)
        bed = level + 0.8 - (LAKE_DEPTH + 0.8) * np.minimum(inside * 1.7, 1)
        near = 1 - smooth(rim, rim + 60, away)
        height = np.where(away < rim, np.minimum(bed, level + 0.8), height + near * (np.maximum(level + 0.8, height * 0.4 + (level + 0.8) * 0.6) - height))
        cover = np.maximum(cover, 1 - smooth(rim - 6, rim + 8, away))
        lakes.append(dict(centre=centre, level=level, edge=edge, spread=float(spread.min())))
    # Cheapest downhill way between them, on whichever side of the track they lie.
    k = 2
    ground = base[::k, ::k] + np.where((distance[::k, ::k] < RIVER_GAP) | (distance[::k, ::k] > 540), 1e4, 0)
    if PAD: ground = ground + np.where(beside_pad(x, z)[::k, ::k] < 60, 1e4, 0)
    cell = lambda p: (round((p[1] - LATERAL[0]) / STEP / k), round((p[0] - ARC[0]) / STEP / k))
    path = np.array(cheapest(ground, cell(lakes[0]["centre"]), cell(lakes[1]["centre"]), STEP * k), float) * STEP * k
    way = np.stack([running(path[:, 1], 2) + ARC[0], running(path[:, 0], 2) + LATERAL[0]], 1)
    far = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(way, axis=0).T))])
    even = np.arange(0, far[-1], 8.0)
    way = np.stack([np.interp(even, far, way[:, i]) for i in (0, 1)], 1)
    side = np.gradient(way, axis=0)
    side = np.stack([side[:, 1], -side[:, 0]], 1) / np.hypot(*side.T)[:, None]
    way += side * (9 * np.sin(even / 47) + 6 * np.sin(even / 23 + 1))[:, None] * smooth(0, 200, np.minimum(even, even[-1] - even))[:, None]
    ix, iz = ((way[:, 0] - ARC[0]) / STEP).round().astype(int), ((way[:, 1] - LATERAL[0]) / STEP).round().astype(int)
    level = running(height[iz, ix], 4) - 1.0
    level = np.minimum(np.minimum.accumulate(np.minimum(level, lakes[0]["level"])), lakes[0]["level"])
    level = np.maximum(level, lakes[1]["level"])
    level = np.minimum.accumulate(running(level, 3))
    # Start and end just inside the lakes' edges, at the lakes' own levels.
    wet = [np.hypot(*(way - v["centre"]).T) < v["edge"].min() - 12 for v in lakes]
    first, last = np.flatnonzero(wet[0]).max(), np.flatnonzero(wet[1]).min() + 1
    way, level, even = way[first:last], level[first:last], even[first:last] - even[first]
    out = lakes[0]["level"] - 0.05 * np.arange(len(way))
    level = np.where(np.arange(len(way)) < 6, lakes[0]["level"], np.maximum(level, out - 0.9 * np.maximum(np.arange(len(way)) - 6, 0)))
    level = np.minimum.accumulate(np.minimum(level, lakes[0]["level"]))
    level[-4:] = lakes[1]["level"]
    ix, iz = ix[first:last], iz[first:last]
    near, flow = np.full(base.shape, 1e9), np.zeros(base.shape)
    for p, h in zip(way, level):
        x0, z0 = int((p[0] - ARC[0] - 60) / STEP), int((p[1] - LATERAL[0] - 60) / STEP)
        area = (slice(z0, z0 + 17), slice(x0, x0 + 17))
        d = np.hypot(x[area] - p[0], z[area] - p[1])
        closer = d < near[area]
        near[area], flow[area] = np.where(closer, d, near[area]), np.where(closer, h, flow[area])
    profile = flow - RIVER_DEPTH + (RIVER_DEPTH + BANK_LIFT) * smooth(RIVER, BANK, near)
    carved = profile + (height - profile) * smooth(BANK, VALE, near)
    # Lake beds and the track keep their shape.
    lake = cover > 0.9
    height = np.where(lake, np.minimum(height, carved), carved) * (distance > 34) + height * (distance <= 34)
    cover = np.maximum(cover, 1 - smooth(BANK - 5, BANK + 5, near))
    info = dict(river=[[round(float(a), 1), round(float(b), 1), round(float(h), 2)] for (a, b), h in zip(way, level)],
        lakes=[dict(centre=[float(c) for c in v["centre"]], level=round(v["level"], 2), edge=[round(float(e), 1) for e in v["edge"]]) for v in lakes])
    print(f"river {even[-1]:.0f} m from {level[0]:.0f} to {level[-1]:.0f} m, nearest track {np.hypot(way[:, None, 0] - line[None, :, 0], way[:, None, 1] - line[None, :, 1]).min():.0f} m, deepest cutting {(base[iz, ix] - level).max():.1f} m, lakes {[(v['centre'].tolist(), round(v['level']), round(v['spread'])) for v in lakes]}")
    return height, cover, info

def beside_pad(x, z):
    """Metres outside the tower's rectangle, 0 within it."""
    arc, lateral, turn, half_x, half_z, _ = PAD
    dx, dz = x - arc, z - lateral
    u, v = dx * np.cos(turn) - dz * np.sin(turn), dx * np.sin(turn) + dz * np.cos(turn)
    return np.hypot(np.maximum(np.abs(u) - half_x, 0), np.maximum(np.abs(v) - half_z, 0))

def ledges(height, arcs, laterals):
    """Steep rock stepped into walls and level benches, as dolomite weathers.
    Height still always rises with height, so no overhangs or false pits."""
    x, z = np.meshgrid(arcs, laterals)
    gz, gx = np.gradient(height, STEP)
    steep = smooth(0.55, 1.05, np.hypot(gx, gz))
    # Beds dip and fold, so one bed is met at different heights along the valley.
    lift = 0.045 * (x - ARC[0]) - 0.03 * (z - LATERAL[0]) + 95 * np.sin(x / 1130 + 1.3 * np.sin(z / 1470)) + 60 * np.sin(z / 710 + np.sin(x / 940))
    # No two beds are equally thick or equally hard. Thick ones and thin ones
    # each come and go along the wall.
    def patch(cell, seed):
        n = np.random.default_rng(seed).uniform(0, 1, (int(12000 / cell) + 3, int(12000 / cell) + 3))
        u, v = (x - ARC[0]) / cell, (z - LATERAL[0]) / cell
        i, j = u.astype(int), v.astype(int)
        u, v = smooth(0, 1, u - i), smooth(0, 1, v - j)
        return (n[j, i] * (1 - u) + n[j, i + 1] * u) * (1 - v) + (n[j + 1, i] * (1 - u) + n[j + 1, i + 1] * u) * v
    for thin, thick, share, seed in ((55.0, 330.0, 0.7, 5), (18.0, 120.0, 0.45, 6)):
        draw = np.random.default_rng(seed + 40)
        beds = np.exp(draw.uniform(np.log(thin), np.log(thick), 400))
        edges = np.cumsum(beds) - 1500.0
        level = height + lift
        assert edges[-1] > level.max() and level.min() > edges[0]
        which = np.searchsorted(edges, level) - 1
        bed = beds[which + 1]
        turn = 2 * np.pi * (level - edges[which]) / bed
        strength = LEDGES * share * steep * draw.uniform(0.1, 1.0, 400)[which] * smooth(0.3, 0.75, patch(430.0, seed))
        height = height - strength * bed / (2 * np.pi) * (np.sin(turn) + 0.2 * np.sin(2 * turn)) / 1.2
    return height

def main():
    folder, out = Path(sys.argv[1]), Path(sys.argv[2])
    globals().update(SITES[sys.argv[3] if len(sys.argv) > 3 else "tatra"])
    arcs, laterals = np.arange(ARC[0], ARC[1] + 1, STEP, float), np.arange(LATERAL[0], LATERAL[1] + 1, STEP, float)
    meta = json.loads((folder / "millstreet.json").read_text())
    camera = meta["camera_px"]
    zero = np.memmap(folder / "millstreet.r16", "<u2", "r", shape=(meta["h"], meta["w"]))[camera[1], camera[0]] / meta["h_scale"]
    home = elevation(folder, "millstreet", camera, (0, 0), arcs, laterals, linear) - zero
    peaks = elevation(folder, SOURCE, PIXEL, AT, arcs, laterals, cubic) - FLOOR + MOUTH
    inside = np.minimum(smooth(CORE[0] - FADE[0], CORE[0], arcs), smooth(CORE[1] + FADE[0], CORE[1], arcs))[None, :] \
        * np.minimum(smooth(CORE[2] - FADE[1], CORE[2], laterals), smooth(CORE[3] + FADE[1], CORE[3], laterals))[:, None]
    base = home + inside * (peaks - home)
    if PAD:
        gap = beside_pad(*np.meshgrid(arcs, laterals))
        pad = float(base[gap <= 0].mean())
        print(f"pad at {pad:.1f} m, ground there was {base[gap <= 0].min():.0f} to {base[gap <= 0].max():.0f}")
        base = pad + (base - pad) * smooth(0.0, PAD[5], gap - 40)
    # Track on a 24 m grid, then smoothed in plan and in height.
    k = 3
    coarse = base[::k, ::k]
    cell = lambda p: (round((p[1] - LATERAL[0]) / STEP / k), round((p[0] - ARC[0]) / STEP / k))
    if PAD: coarse = coarse + np.where(gap[::k, ::k] < 90, 1e4, 0)
    stops, steps = [TRACK_FROM, *VIA, TRACK_TO], []
    for here, there in zip(stops, stops[1:]): steps += cheapest(coarse, cell(here), cell(there), STEP * k)[len(steps) > 0:]
    path = np.array(steps, float) * STEP * k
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
    if LEDGES: height += (ledges(height, arcs, laterals) - height) * smooth(60.0, 260.0, distance) * smooth(200.0, 900.0, rim)
    on_track = 1 - smooth(HALF_WIDTH, SHOULDER, distance)
    height += on_track * (bed - height)
    # Scenery is placed on the dry valley, so adding water moves nothing else.
    trees, rocks = scenery(height, arcs, laterals, line)
    height, cover, water = add_water(height, base, distance, arcs, laterals, line)
    def dry(rows, radius):
        return [r for r in rows if at(cover, np.array([r[:2]]))[0] < 0.02 and all(at(cover, np.array([[r[0] + a, r[1] + b]]))[0] < 0.3 for a, b in ((radius(r), 0), (-radius(r), 0), (0, radius(r)), (0, -radius(r))))]
    trees, rocks = dry(trees, lambda r: 3.0), dry(rocks, lambda r: r[2])
    low, scale = float(np.floor(height.min())), 30.0
    packed = np.round((height - low) * scale)
    assert packed.max() < 65536
    out.mkdir(parents=True, exist_ok=True)
    packed.astype("<u2").tofile(out / "height.r16")
    gz, gx = np.gradient(height, STEP)
    size = np.sqrt(gx * gx + gz * gz + 1)
    dirt = np.maximum(1 - smooth(0.0, 12.0, distance), cover)
    ground = np.stack([-gx / size * 0.5 + 0.5, -gz / size * 0.5 + 0.5, dirt, spur * 0.5 + 0.5], -1)
    Image.fromarray(np.round(ground * 255).astype("u1")).save(out / "ground.png", optimize=True)
    info = dict(arc=ARC[0], lateral=LATERAL[0], step=STEP, columns=len(arcs), rows=len(laterals), low=low, scale=scale,
        source="Terrarium elevation tiles, " + NAME, track=[[round(float(a), 1), round(float(b), 1)] for a, b in line[::3]],
        **water, trees=trees, rocks=rocks)
    if PAD: info["pad"] = dict(arc=PAD[0], lateral=PAD[1], level=round(pad, 2))
    (out / "valley.json").write_text(json.dumps(info) + "\n", newline="\n")
    grade = np.degrees(np.arctan(np.abs(np.diff(level)) / 8))
    print(f"trees {len(trees)}, rocks {len(rocks)}, heights {height.min():.0f} to {height.max():.0f}, track {even[-1]:.0f} m, climbs {level[0]:.0f} to {level[-1]:.0f} m, steepest {grade.max():.1f} deg, 95% under {np.percentile(grade, 95):.1f}")

if __name__ == "__main__": main()
