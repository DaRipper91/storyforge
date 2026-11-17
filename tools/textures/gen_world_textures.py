#!/usr/bin/env python3
"""Bake the procedural world textures for the Tabletop hub (numpy + Pillow, no external art).

Everything is generated from noise/voronoi/brick maths, so the output is original work (no
third-party assets; see godot/assets/textures/PROVENANCE.md). Each material is written as an
albedo PNG plus a tangent-space normal PNG, all tileable 512x512.

  python3 tools/textures/gen_world_textures.py [out_dir]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "godot/assets/textures/world"


def rng_for(name):
    return np.random.default_rng(sum(map(ord, name)) * 7919)


def fbm(rng, beta=2.0, size=N):
    """Tileable 1/f^beta noise in [0,1] (FFT-filtered white noise)."""
    w = rng.standard_normal((size, size))
    f = np.fft.fftfreq(size)
    r = np.sqrt(f[:, None] ** 2 + f[None, :] ** 2)
    r[0, 0] = 1.0
    sp = np.fft.fft2(w) / (r ** (beta / 2.0))
    sp[0, 0] = 0
    out = np.real(np.fft.ifft2(sp))
    out -= out.min()
    return out / out.max()


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def voronoi(rng, cells):
    """Tileable voronoi: returns F1, F2 (in unit-torus distance) and the id of the nearest cell."""
    g = cells
    jit = rng.random((g, g, 2))
    pts = (np.stack(np.meshgrid(np.arange(g), np.arange(g), indexing="ij"), -1) + 0.25 + 0.5 * jit) / g
    pts = pts.reshape(-1, 2)
    ys, xs = np.mgrid[0:N, 0:N] / N
    best1 = np.full((N, N), 9.0)
    best2 = np.full((N, N), 9.0)
    ident = np.zeros((N, N), int)
    for i, (py, px) in enumerate(pts):
        dy = np.abs(ys - py)
        dy = np.minimum(dy, 1 - dy)
        dx = np.abs(xs - px)
        dx = np.minimum(dx, 1 - dx)
        d = np.sqrt(dx * dx + dy * dy)
        m1 = d < best1
        best2 = np.where(m1, best1, np.minimum(best2, d))
        ident = np.where(m1, i, ident)
        best1 = np.where(m1, d, best1)
    return best1, best2, ident


def blocks(rng, rows, per_row, gap, jitter=0.35):
    """Running-bond masonry: returns (height 0..1, per-block id, edge distance in blocks)."""
    ys, xs = np.mgrid[0:N, 0:N] / N
    row = np.floor(ys * rows).astype(int)
    fy = ys * rows - row
    height = np.zeros((N, N))
    ident = np.zeros((N, N), int)
    edge = np.zeros((N, N))
    for r in range(rows):
        # random cut positions along the row, wrapped so the tile repeats
        n = per_row
        cuts = ((np.arange(n) + (0.5 if r % 2 else 0.0) + (rng.random(n) - 0.5) * jitter) / n)
        cuts = np.sort(cuts % 1.0)
        m = row == r
        xr = xs[m]
        idx = np.searchsorted(cuts, xr, side="right") - 1
        left = cuts[idx % n]
        right = cuts[(idx + 1) % n] + np.where(idx + 1 >= n, 1.0, 0.0)
        xx = np.where(xr < cuts[0], xr + 1.0, xr)
        left = np.where(xr < cuts[0], cuts[-1], left)
        right = np.where(xr < cuts[0], cuts[0] + 1.0, right)
        w = np.maximum(right - left, 1e-3)
        ex = np.minimum(xx - left, right - xx) / (w * 0.5)
        ey = np.minimum(fy[m], 1 - fy[m]) * 2.0
        e = np.minimum(ex * w * N, ey * (N / rows) * 0.5)
        edge[m] = e
        ident[m] = r * 97 + (idx % n)
    px_gap = gap * N
    height = smooth(edge, 0.0, px_gap * 1.8)
    return height, ident, edge


def to_normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    ln = np.sqrt(dx * dx + dy * dy + nz * nz)
    n = np.stack([-dx / ln, dy / ln, nz / ln], -1)  # +Y up (OpenGL), as Godot expects
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def hash_color(ident, palette, rng):
    pal = np.array(palette)
    k = rng.integers(0, len(pal), ident.max() + 1)
    jitter = 0.85 + 0.3 * rng.random(ident.max() + 1)
    return pal[k] * jitter[:, None][ident], k


def save(name, albedo, normal):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(albedo, 0, 1) * 255).astype(np.uint8)).save(OUT / f"{name}_albedo.png", optimize=True)
    Image.fromarray(normal).save(OUT / f"{name}_normal.png", optimize=True)
    print("wrote", name)


def cobble():
    rng = rng_for("cobble")
    f1, f2, ident = voronoi(rng, 11)
    edge = f2 - f1
    dome = smooth(edge, 0.0, 0.035)
    h = dome * (1.0 - 0.35 * smooth(f1, 0.0, 0.07)) + 0.06 * fbm(rng, 2.5)
    pal = [(0.30, 0.28, 0.26), (0.26, 0.26, 0.27), (0.34, 0.30, 0.25), (0.22, 0.22, 0.24), (0.31, 0.27, 0.22)]
    cid = np.stack([ident] * 3, -1)
    base = np.array(pal)[rng.integers(0, len(pal), ident.max() + 1)][ident]
    base = base * (0.8 + 0.4 * rng.random(ident.max() + 1))[ident][..., None]
    grime = fbm(rng, 2.2)
    moss = smooth(fbm(rng, 3.0), 0.62, 0.8) * (1.0 - dome * 0.7)
    col = base * (0.75 + 0.5 * grime[..., None])
    col = col * (0.5 + 0.5 * dome[..., None])
    col = col * (1 - moss[..., None] * 0.6) + np.array([0.10, 0.15, 0.06]) * moss[..., None] * 0.7
    col += 0.03 * (rng.random((N, N, 1)) - 0.5)
    save("cobble", col, to_normal(h, 5.0))


def masonry(name, rows, per_row, pal, gap, nstrength, moss_amt):
    rng = rng_for(name)
    h, ident, edge = blocks(rng, rows, per_row, gap)
    base = np.array(pal)[rng.integers(0, len(pal), ident.max() + 1)][ident]
    base = base * (0.8 + 0.35 * rng.random(ident.max() + 1))[ident][..., None]
    pit = fbm(rng, 2.0)
    chip = fbm(rng, 1.2)
    hh = h * (0.85 + 0.25 * pit) - 0.12 * smooth(chip, 0.7, 0.9) * h
    col = base * (0.7 + 0.6 * pit[..., None]) * (0.55 + 0.45 * h[..., None])
    moss = smooth(fbm(rng, 3.0), 0.6, 0.78) * moss_amt * (1 - h * 0.5)
    col = col * (1 - moss[..., None] * 0.55) + np.array([0.09, 0.14, 0.05]) * moss[..., None] * 0.6
    col += 0.025 * (rng.random((N, N, 1)) - 0.5)
    save(name, col, to_normal(hh, nstrength))


def grass():
    rng = rng_for("grass")
    a, b, c = fbm(rng, 2.0), fbm(rng, 2.6), fbm(rng, 1.4)
    dirt = smooth(b, 0.55, 0.72)
    g1 = np.array([0.13, 0.19, 0.08])
    g2 = np.array([0.21, 0.26, 0.11])
    d1 = np.array([0.22, 0.17, 0.11])
    col = g1 + (g2 - g1) * a[..., None]
    col = col * (1 - dirt[..., None]) + d1 * (0.8 + 0.4 * c[..., None]) * dirt[..., None]
    blade = rng.random((N, N))
    col *= (0.88 + 0.24 * blade[..., None])
    pebbles = smooth(rng.random((N, N)), 0.992, 1.0)
    col = col * (1 - pebbles[..., None]) + np.array([0.32, 0.30, 0.27]) * pebbles[..., None]
    h = 0.5 * c + 0.5 * blade * (1 - dirt) + 0.4 * pebbles
    save("grass", col, to_normal(h, 2.0))


def wood():
    rng = rng_for("wood")
    planks = 8
    ys, xs = np.mgrid[0:N, 0:N] / N
    pid = np.floor(xs * planks).astype(int)
    fx = xs * planks - pid
    tone = (0.75 + 0.5 * rng.random(planks))[pid]
    # stretched grain noise: wide in y, tight in x
    g = fbm(rng, 2.4)
    grain = 0.5 + 0.5 * np.sin((xs * 60 + g * 9.0 + pid * 3.1) * np.pi)
    knots = smooth(fbm(rng, 3.0), 0.7, 0.85)
    seam = smooth(np.minimum(fx, 1 - fx), 0.0, 0.05)
    base = np.array([0.27, 0.17, 0.09])
    col = base * (tone[..., None]) * (0.7 + 0.45 * grain[..., None]) * (1 - 0.35 * knots[..., None])
    col *= (0.25 + 0.75 * seam[..., None])
    h = seam * (0.7 + 0.2 * grain) - 0.2 * knots
    save("wood", col, to_normal(h, 3.0))


def rock():
    rng = rng_for("rock")
    a, b = fbm(rng, 2.2), fbm(rng, 1.6)
    ridge = 1 - np.abs(2 * b - 1)
    cracks = smooth(ridge, 0.88, 0.98)
    h = 0.6 * a + 0.5 * ridge - 0.5 * cracks
    col = np.array([0.30, 0.28, 0.26]) * (0.55 + 0.9 * smooth(a, 0.2, 0.8)[..., None])
    col = col * (1 - 0.6 * cracks[..., None])
    moss = smooth(fbm(rng, 3.0), 0.66, 0.82)
    col = col * (1 - moss[..., None] * 0.5) + np.array([0.09, 0.14, 0.05]) * moss[..., None] * 0.6
    col += 0.008 * (rng.random((N, N, 1)) - 0.5)
    save("rock", col, to_normal(h, 6.0))


if __name__ == "__main__":
    cobble()
    masonry("flags", 4, 3, [(0.36, 0.33, 0.29), (0.30, 0.29, 0.28), (0.33, 0.28, 0.23), (0.26, 0.26, 0.28)], 0.012, 4.0, 0.5)
    masonry("wall", 8, 5, [(0.40, 0.36, 0.30), (0.34, 0.31, 0.28), (0.38, 0.32, 0.25), (0.30, 0.30, 0.31)], 0.008, 4.5, 0.8)
    masonry("roof", 12, 8, [(0.20, 0.12, 0.10), (0.17, 0.11, 0.10), (0.24, 0.15, 0.11), (0.15, 0.13, 0.13)], 0.006, 3.5, 0.5)
    grass()
    wood()
    rock()
