"""Bake fly-over ground: real places along the ring as 12.5 km pages.

    python -B tools/terrain-lab/bake_flyover.py <elevation folder> <output folder> <first page> <pages>

Pages follow the ring's own layout: home (Cork and Kerry) round arc 0, then the
places listed in ring_vibes.gd PATCHES. Page n starts at arc n*12500 and there are
four across the width. The elevation folder is only read.

A .page file is: height size (u32), height PNG, colour WebP. Heights are u16 in
eighths of a metre above -1024 m, low byte in L and high byte in A, one per 31.25 m.
"""
import io
import json
import re
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
PAGE, CELLS, COLOUR = 12500.0, 400, 800
CIRCUMFERENCE, HALF_WIDTH, TILE = 3_000_000.0, 25000.0, 200.0
JOIN = 4000.0       # regional_join.gd WIDTH
EDGE = 3000.0       # width of the return to the old distant ground at the last page
GAIN = 1.35         # ring_vibes.gdshader sat_gain
BLOCK, SEAM_FADE = 128, 260.0   # photograph pixels
BAND_ROWS = np.array([-25000, -22000, -19000, -16000, -13000, -10000, -8000, -3500, -1000, 0,
                      1000, 3500, 8000, 10000, 13000, 16000, 19000, 22000, 25000], float)


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def bilinear(field, x, y):
    x = np.clip(x, 0, field.shape[1] - 1.0001)
    y = np.clip(y, 0, field.shape[0] - 1.0001)
    ix, iy = x.astype(int), y.astype(int)
    u, v = x - ix, y - iy
    if field.ndim == 3:
        u, v = u[..., None], v[..., None]
    return ((field[iy, ix] * (1 - u) + field[iy, ix + 1] * u) * (1 - v)
            + (field[iy + 1, ix] * (1 - u) + field[iy + 1, ix + 1] * u) * v)


class Place:
    def __init__(self, folder, name, centre=None):
        meta = json.loads((folder / f"{name}.json").read_text())
        self.name, self.mpp, self.scale = name, meta["m_per_px"], float(meta.get("h_scale", 16))
        self.w, self.h = int(meta["w"]), int(meta["h"])
        self.heights = np.memmap(folder / f"{name}.r16", "<u2", "r").reshape(self.h, self.w)
        # Pixel under (arc, lateral) zero; lateral runs up the picture.
        self.at = meta["camera_px"] if centre is None else (self.w / 2, self.h / 2)
        self.centre = centre or 0.0
        self.folder = folder
        self.picture = self.small = None

    def pixel(self, arc, lateral):
        d = arc - self.centre
        d = d - CIRCUMFERENCE * np.floor(d / CIRCUMFERENCE + .5)
        return self.at[0] + d / self.mpp, self.at[1] - lateral / self.mpp

    def height(self, arc, lateral):
        x, y = self.pixel(arc, lateral)
        return bilinear(self.heights, x, y) / self.scale

    def coarse(self, arc, lateral):
        """The 512 map that the old distant ground stands on."""
        if self.small is None:
            self.small = np.fromfile(self.folder / f"{self.name}_512.r16", "<u2").reshape(512, 512)
        x, y = self.pixel(arc, lateral)
        return bilinear(self.small, x / (self.w // 512) - .5, y / (self.h // 512) - .5) / self.scale

    def colour(self, arc, lateral):
        if self.picture is None:
            self.picture = np.asarray(Image.open(self.folder / f"{self.name}_sat.dat").convert("RGB"))
            self.seams = seams(self.picture)
            print(f"{self.name}: photograph seams at {[(('column', 'row')[s[0]], s[1]) for s in self.seams]}", flush=True)
        x, y = self.pixel(arc, lateral)
        x, y = x / self.w * self.picture.shape[1] - .5, y / self.h * self.picture.shape[0] - .5
        result = bilinear(self.picture, x, y)
        for axis, line, blocks, jump in self.seams:
            across, along = (x, y) if axis == 0 else (y, x)
            away = across - line
            share = np.stack([np.interp(along / BLOCK - .5, blocks, jump[:, c]) for c in range(3)], -1)
            # Half the step each side, faded over a few kilometres.
            result = result * np.exp(-share * (np.where(away > 0, .5, -.5) * np.exp(-np.abs(away) / SEAM_FADE))[..., None])
        return result


def seams(picture):
    """Long straight steps in brightness, where satellite scenes were butted together.

    Fields have short edges in every direction. A seam is one exact row or column
    whose step keeps its sign for kilometres.
    """
    found = []
    light = np.log(picture.mean(2, dtype=np.float32) + 6)
    for axis in (0, 1):
        turned = light if axis == 0 else light.T
        whole = picture if axis == 0 else picture.transpose(1, 0, 2)
        n = turned.shape[0] // BLOCK
        step = np.stack([np.diff(turned[b * BLOCK:(b + 1) * BLOCK], axis=1).mean(0) for b in range(n)])
        step = step[:, 1:] + step[:, :-1]
        step /= np.median(np.abs(step), axis=1, keepdims=True) * 1.48
        run = np.stack([np.abs(step[b:b + 6].sum(0)) / 6 ** .5 for b in range(n - 5)])
        taken = []
        for line in np.argsort(-run.max(0))[:200]:
            strong = np.flatnonzero(run[:, line] > 7)
            if run[:, line].max() < 13 or len(strong) < 6 or any(abs(line - t) < 40 for t in taken):
                continue
            taken.append(line)
            if line < 60 or line > turned.shape[1] - 60:
                continue
            low, high = strong[0], strong[-1] + 6
            jump = []
            for b in range(n):
                part = slice(b * BLOCK, (b + 1) * BLOCK)
                left, right = (np.median(whole[part, a:z], axis=(0, 1)) + 4.0 for a, z in ((line - 40, line - 1), (line + 3, line + 42)))
                jump.append(np.log(right / left) if low <= b < high else np.zeros(3))
            jump = np.array(jump)
            for b, old in enumerate(jump.copy()):
                near = [i for i in range(b - 3, b + 4) if low <= i < high]
                jump[b] = np.median([np.log(1) + jump[i] if i != b else old for i in near], axis=0) if low <= b < high else 0
            found.append((axis, int(line) + 1.0, np.arange(n), jump))
    return found


def noise(arc, lateral, size, seed):
    """Smooth value noise, continuous over the whole ring."""
    x, y = arc / size, lateral / size
    ix, iy = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    u, v = smooth(0, 1, x - ix), smooth(0, 1, y - iy)

    def corner(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 144665) & 0x7FFFFFFF
        n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
        return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
    return ((corner(ix, iy) * (1 - u) + corner(ix + 1, iy) * u) * (1 - v)
            + (corner(ix, iy + 1) * (1 - u) + corner(ix + 1, iy + 1) * u) * v)


def layout(folder):
    source = Path(__file__).resolve().parents[2] / "game/mocks/ring_vibes.gd"
    block = source.read_text(encoding="utf-8").split("const PATCHES := [")[1].split("\n]")[0]
    found = re.findall(r'^\s*\{"name": "(\w+)", "arc_pct": ([\d.]+)', block, re.M)
    return [Place(folder, name, float(share) * CIRCUMFERENCE) for name, share in found]


def main():
    folder, out, first, count = Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4])
    out.mkdir(parents=True, exist_ok=True)
    home, places = Place(folder, "millstreet"), layout(folder)
    # Drivable home tiles end here; same sum as regional_join.gd configure().
    limit = np.floor((-home.at[0] * home.mpp + (home.w - 2) * home.mpp - 1) / TILE) * TILE
    level = float(home.height(np.array([0.0]), np.array([0.0]))[0])
    end = (first + count) * PAGE

    def owner(arc):
        return min(places, key=lambda p: abs(p.centre - arc))

    def sample(arc, lateral, kind):
        """Home up to its edge, then a join into whichever place owns the arc."""
        shape = arc.shape + ((3,) if kind == "colour" else ())
        away = np.zeros(shape)
        for place in places:
            mask = np.array([owner(a) is place for a in arc[0]])
            if mask.any() and arc[0][mask].max() > limit:
                away[:, mask] = getattr(place, kind)(arc[:, mask], lateral[:, mask])
        # Past its edge the home ground continues as its own reflection.
        inside = limit - np.abs(arc - limit)
        near = arc[0] < limit + JOIN + 1
        result = away
        if near.any():
            # Slanted as well as reflected, or the fold would show from above.
            slant = np.clip(lateral + .8 * np.maximum(0, arc - limit), -HALF_WIDTH, HALF_WIDTH)
            own = getattr(home, kind)(inside[:, near], slant[:, near])
            d = arc[:, near] - limit
            if kind == "colour":
                # A wandering border, not a ruled line, between two photographs.
                d = d - 1700 + 3000 * (noise(arc[:, near], lateral[:, near], 900, 3) - .5) + 900 * (noise(arc[:, near], lateral[:, near], 260, 4) - .5)
                share = smooth(0, 1400, d)[..., None]
            else:
                share = smooth(0, JOIN, d)
            result[:, near] = own * (1 - share) + away[:, near] * share
        return result

    total = 0
    only = int(sys.argv[5]) if len(sys.argv) > 5 else None
    if only is None:
        # One process a page column, two at a time: each holds the photographs.
        jobs = list(range(first, first + count))
        while jobs:
            running = [subprocess.Popen([sys.executable, "-B", __file__, *sys.argv[1:5], str(j)]) for j in jobs[:2]]
            jobs = jobs[2:]
            if any([r.wait() for r in running]):
                sys.exit("a page column failed")
        print(f"{sum(p.stat().st_size for p in out.glob('*.page'))/1e6:.2f} MB, home ends at {limit:.0f}, level {level:.2f}")
        return
    for index in [only]:
        for row in range(4):
            arcs = index * PAGE + np.arange(CELLS + 1) * PAGE / CELLS
            lats = -HALF_WIDTH + row * PAGE + np.arange(CELLS + 1) * PAGE / CELLS
            arc, lateral = np.meshgrid(arcs, lats)
            h = sample(arc, lateral, "height")
            if arcs[-1] > end - EDGE:
                # The old ground has a row each kilometre. The last 600 m lie on it,
                # so the shader can mix the two there.
                rows = np.arange(end - 4000, end + 1, 1000)
                a3, l3 = np.meshgrid(rows, BAND_ROWS)
                coarse = owner(end).coarse(a3, l3)
                across = np.stack([np.interp(lats, BAND_ROWS, column) for column in coarse.T])
                old = np.stack([np.interp(arcs, rows, line, left=line[0]) for line in across.T])
                h += (old - h) * smooth(end - EDGE, end - 700, arc)
            h -= level
            code = np.clip(np.rint((h + 1024) * 8), 0, 65535).astype("<u2")
            picture = io.BytesIO()
            Image.fromarray(code.view(np.uint8).reshape(CELLS + 1, CELLS + 1, 2), "LA").save(picture, "PNG", optimize=True)
            fine = np.arange(COLOUR + 1) * PAGE / COLOUR
            a2, l2 = np.meshgrid(index * PAGE + fine, -HALF_WIDTH + row * PAGE + fine)
            soil = 0
            for shift in ((-.25, -.25), (.25, -.25), (-.25, .25), (.25, .25)):
                soil = soil + sample(a2 + shift[0] * PAGE / COLOUR, l2 + shift[1] * PAGE / COLOUR, "colour") / 4
            photo = io.BytesIO()
            Image.fromarray(np.clip(np.rint(soil), 0, 255).astype(np.uint8), "RGB").save(photo, "WEBP", quality=82, method=6)
            data = struct.pack("<I", len(picture.getvalue())) + picture.getvalue() + photo.getvalue()
            (out / f"{index:03d}_{row}.page").write_bytes(data)
            total += len(data)
            print(f"page {index} {row}: {h.min():.0f}..{h.max():.0f} m, height {len(picture.getvalue())/1024:.0f} KB, colour {len(photo.getvalue())/1024:.0f} KB", flush=True)


if __name__ == "__main__":
    main()
