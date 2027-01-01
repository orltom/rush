#!/usr/bin/env python3
"""Render the three race signals: count, GO and finish. Tones only, no recordings."""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100


def peak(signal, top=0.9):
    return signal * top / np.abs(signal).max()


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def edges(signal, attack=0.001, release=0.02):
    count = len(signal)
    rise, fall = max(1, int(attack * RATE)), max(1, int(release * RATE))
    signal = signal.copy()
    signal[:rise] *= np.linspace(0, 1, rise)
    signal[count - fall :] *= np.linspace(1, 0, fall)
    return signal


def add(target, part, at, gain=1.0):
    start = int(at * RATE)
    stop = min(len(target), start + len(part))
    if stop > start:
        target[start:stop] += part[: stop - start] * gain


def tone(freqs, length, decay, bright=0.25):
    t = seconds(length)
    out = np.zeros(len(t))
    for freq in freqs:
        out += np.sin(2 * np.pi * freq * t) + bright * np.sin(4 * np.pi * freq * t)
    return edges(out / len(freqs) * np.exp(-t / decay), 0.004, 0.06)


def finish():
    """A rising open chord, in the key of the music."""
    out = np.zeros(int(2.2 * RATE))
    for index, freq in enumerate([293.66, 440.0, 587.33, 880.0]):
        add(out, tone([freq, freq * 1.003], 2.0 - index * 0.1, 0.7), index * 0.09, 0.8)
    return edges(peak(out, 0.7), 0.002, 0.4)


def save(folder, name, signal, rate=RATE):
    folder.mkdir(parents=True, exist_ok=True)
    data = np.round(np.clip(signal, -1, 1) * 32767).astype("<i2")
    with wave.open(str(folder / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(data.tobytes())
    print(f"{name:18s} {len(data) / rate:5.2f} s  peak {np.abs(signal).max():.2f}")


def main():
    race = Path(sys.argv[1]) / "audio"
    save(race, "count", peak(tone([587.33], 0.28, 0.09), 0.6))
    save(race, "go", peak(tone([880.0, 1174.66], 0.8, 0.25), 0.7))
    save(race, "finish", finish())


if __name__ == "__main__":
    main()
