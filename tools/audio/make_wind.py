#!/usr/bin/env python3
"""Render the wind of the snowstorm as a loop.

Usage: make_wind.py <target.ogg>

Noise through resonances that wander: a deep roar, a howl around the rocks that rises with
every gust, and fine snow that hisses past."""
import sys

import numpy as np
from studio import RATE, TAU, Loop, save

LENGTH_S = 24


def main():
    loop = Loop(1, 1, LENGTH_S, 7)
    t = np.arange(loop.total) / loop.total
    rng = np.random.default_rng(12)
    gust = sum(np.sin(TAU * k * t + p) / k**0.5 for k, p in ((1, .4), (2, 2.1), (3, 4.0), (5, 1.2), (8, 5.1)))
    gust = (gust - gust.min()) / (gust.max() - gust.min())
    freq = np.fft.rfftfreq(loop.total, 1 / RATE)
    mix = np.zeros((2, loop.total))
    for channel in range(2):
        noise = np.fft.rfft(rng.standard_normal(loop.total))
        def band(tone, width):
            out = np.fft.irfft(noise * np.exp(-0.5 * (np.log2(np.maximum(freq, 1) / tone) / width) ** 2), loop.total)
            return out / np.std(out)
        roar = band(150, 0.9) * (0.45 + 0.55 * gust)
        hiss = band(4200, 0.8) * (0.15 + 0.85 * gust**1.6)
        # A howl slides between narrow bands, so its pitch follows the gust.
        tones = [340 * 2 ** (i / 6) for i in range(9)]
        howl = np.zeros(loop.total)
        for i, tone in enumerate(tones):
            near = np.exp(-0.5 * ((gust * 8 - i) / 0.9) ** 2)
            howl += band(tone, 0.035) * near
        mix[channel] = roar + 0.55 * howl * gust + 0.16 * hiss
    save(loop.finish(mix), sys.argv[1])


if __name__ == "__main__":
    main()
