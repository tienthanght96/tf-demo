#!/usr/bin/env python3
"""Paints game/art/grain.webp: a tiling cloud picture that every shader of game/ takes its noise from."""
import pathlib
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(5)
out = np.zeros((N, N))
for cells, much in [(4, 1), (8, .5), (16, .25), (32, .125), (64, .06)]:
    g = rng.random((cells, cells))
    y, x = np.mgrid[0:N, 0:N] / N * cells
    i, j = x.astype(int), y.astype(int)
    f, h = x - i, y - j
    f, h = (v * v * v * (v * (v * 6 - 15) + 10) for v in (f, h))
    top = g[j % cells, i % cells] * (1 - f) + g[j % cells, (i + 1) % cells] * f
    low = g[(j + 1) % cells, i % cells] * (1 - f) + g[(j + 1) % cells, (i + 1) % cells] * f
    out += much * (top * (1 - h) + low * h)
out = (out - out.min()) / (out.max() - out.min())
even = out.ravel().argsort().argsort().reshape(N, N) / (N * N)  # evenly spread, so thresholds mean what they say
Image.fromarray(((.5 * out + .5 * even) * 255).astype('uint8')).save(pathlib.Path(__file__).parents[1] / 'game/art/grain.webp', lossless=True)
