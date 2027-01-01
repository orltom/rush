#!/usr/bin/env python3
"""Cut and mix the sound effects of the game from openly licensed files.

Usage: prepare_samples.py SOURCES GAME. SOURCES is a cache folder. Missing files are
downloaded from fixed commits on GitHub and checked. docs/SOUND_CREDITS.md names every
author."""
import hashlib
import json
import subprocess
import sys
import urllib.parse
import urllib.request
import wave
from math import gcd
from pathlib import Path

import numpy as np
from scipy.signal import butter, resample_poly, sosfiltfilt

RATE = 44100
RAW = "https://raw.githubusercontent.com"
LOCK = Path(__file__).with_name("sources.json")


class Sources:
    """The downloaded originals, looked up by short names such as `crash/08`."""

    def __init__(self, folder):
        self.folder = folder
        self.lock = json.loads(LOCK.read_text())

    def load(self, name):
        entry = self.lock["files"][name]
        path = self.folder / entry["path"]
        if not path.exists():
            path.parent.mkdir(parents=True, exist_ok=True)
            repo = self.lock["repos"][entry["repo"]]
            url = f"{RAW}/{repo}/{urllib.parse.quote(entry['path'])}"
            path.write_bytes(urllib.request.urlopen(url, timeout=60).read())
        if hashlib.sha256(path.read_bytes()).hexdigest() != entry["sha256"]:
            raise SystemExit(f"{name}: checksum differs")
        probe = subprocess.run(
            ["ffprobe", "-v", "error", "-show_entries", "stream=sample_rate", "-of", "csv=p=0",
             str(path)], capture_output=True, text=True, check=True)
        rate = int(probe.stdout.strip().strip(","))
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1",
                              "-"], capture_output=True, check=True).stdout
        data = np.frombuffer(raw, np.float32).astype(float)
        if rate != RATE:
            step = gcd(rate, RATE)
            data = resample_poly(data, RATE // step, rate // step)
        return data


def cut(signal, start, length, fade_in=0.003, fade_out=0.08):
    part = signal[int(start * RATE) : int((start + length) * RATE)].copy()
    rise, fall = int(fade_in * RATE), min(int(fade_out * RATE), len(part) // 2)
    part[:rise] *= np.linspace(0, 1, rise)
    part[len(part) - fall :] *= np.cos(np.linspace(0, np.pi / 2, fall)) ** 2
    return part


def hit(signal, length=9.0, lead=0.004, fade=0.08):
    """From just before the first loud moment."""
    loud = np.flatnonzero(np.abs(signal) > np.abs(signal).max() * 0.25)[0] / RATE
    return cut(signal, max(0.0, loud - lead), length, 0.001, fade)


def speed(signal, factor):
    """Play faster or slower, pitch included. Lower and slower reads as heavier."""
    count = int(len(signal) / factor)
    return np.interp(np.arange(count) * factor, np.arange(len(signal)), signal)


def band(signal, low=None, high=None):
    if low:
        signal = sosfiltfilt(butter(2, low, "high", fs=RATE, output="sos"), signal)
    if high:
        signal = sosfiltfilt(butter(2, high, "low", fs=RATE, output="sos"), signal)
    return signal


def unit(signal):
    return signal / max(np.abs(signal).max(), 1e-9)


def mix(length, *layers):
    """Layers are (signal, start in seconds, gain). Each is scaled to its own peak first."""
    out = np.zeros(int(length * RATE))
    for signal, at, gain in layers:
        start = int(at * RATE)
        part = unit(signal)[: max(0, len(out) - start)]
        out[start : start + len(part)] += part * gain
    fall = int(0.12 * RATE)
    out[-fall:] *= np.cos(np.linspace(0, np.pi / 2, fall)) ** 2
    return out


def loud(signal, rms_db, top=0.93):
    """Set the level of the loud part and round peaks that would clip."""
    window = np.sqrt(np.convolve(signal**2, np.ones(2205) / 2205, "same")).max()
    signal = signal * 10 ** (rms_db / 20) / window
    return np.tanh(signal / top) * top


def ring_loop(signal, start, length, overlap=0.5):
    """A stretch whose end is blended into its own beginning."""
    count, over = int(length * RATE), int(overlap * RATE)
    part = signal[int(start * RATE) : int(start * RATE) + count + over].copy()
    way = np.linspace(0, np.pi / 2, over)
    part[:over] = part[:over] * np.sin(way) + part[count : count + over] * np.cos(way)
    return part[:count]


def shape(signal, curve):
    """Filter around the loop, so it still closes."""
    spectrum = np.fft.rfft(signal)
    return np.fft.irfft(spectrum * curve(np.fft.rfftfreq(len(signal), 1 / RATE)), len(signal))


def level(signal, rms_db):
    signal = signal - signal.mean()
    signal = signal * 10 ** (rms_db / 20) / np.sqrt(np.mean(signal**2))
    return np.tanh(signal / 0.93) * 0.93


# Series, engine speeds in thousands, and size for bangs and shift sounds.
ENGINES = {
    "balanced": ("su-mid", [1, 2, 4, 6, 8], 1.0),
    "power": ("v8f", [1, 2, 4, 6], 0.84),
    "handling": ("tsp", [1, 2, 4, 6, 8], 1.16),
}


def open_up(loop, amount=0.34):
    """Lift what is weak against its surroundings. The files were darkened for another game,
    which leaves one loud tone and a hum. Afterwards the overtones carry the engine."""
    spectrum = np.fft.rfft(loop)
    freq = np.fft.rfftfreq(len(loop), 1 / RATE)
    power = np.abs(spectrum) ** 2
    marks = np.geomspace(30, 16000, 60)
    around = [np.mean(power[(freq > m / 1.3) & (freq < m * 1.3)]) for m in marks]
    envelope = np.interp(np.log(np.maximum(freq, 1)), np.log(marks), np.log(around))
    slope = 1 / (1 + (freq / 3200) ** 2) * (freq**2 / (freq**2 + 38.0**2))
    gain = np.exp(-amount * (envelope - envelope.max())) * slope
    return np.fft.irfft(spectrum * np.minimum(gain, 60), len(loop))


def engines(src, folder):
    for car, (series, speeds, size) in ENGINES.items():
        own = folder / car
        for index, thousand in enumerate(speeds):
            raw = src.load(f"engines/{series}-{thousand}")
            if len(raw) > 4 * RATE:
                # Three seconds hold whole engine cycles at every one of these speeds.
                raw = ring_loop(raw, 0.5, 3.0)
            loop = open_up(raw)
            pull = np.tanh(loop / np.std(loop) * 0.8)
            save(own, f"engine_{index + 1}_on", level(pull, -17))
            coast = shape(loop, lambda f: 1 / (1 + (f / 650) ** 3))
            save(own, f"engine_{index + 1}_off", halve(level(coast, -21)), RATE // 2)
        middle = src.load(f"engines/{series}-{speeds[len(speeds) // 2]}")
        if len(middle) > 4 * RATE:
            middle = ring_loop(middle, 0.5, 3.0)
        growl = np.tanh(middle / np.std(middle) * 1.6)
        growl = shape(growl, lambda f: (f**2 / (f**2 + 50**2)) / (1 + (f / 420) ** 2))
        save(own, "exhaust", halve(level(growl, -18)), RATE // 2)
        bangs = [("fire/C", 3.1), ("fire/D", 1.85), ("fire/E", 3.55)]
        for take, (name, at) in enumerate(bangs):
            bang = hit(cut(src.load(name), at, 0.6), 0.26, fade=0.14)
            save(own, f"pop_{take + 1}", loud(band(speed(bang, 1.35 * size), 70, 6500), -11))
        up = mix(0.26, (speed(src.load("gear/4a"), 1.15 * size), 0, 1.0),
                 (speed(src.load("gear/1"), 1.3 * size), 0.05, 0.5))
        down = mix(0.3, (speed(src.load("gear/4b"), size), 0, 1.0))
        save(own, "shift_up", loud(up, -14))
        save(own, "shift_down", loud(down, -15))


def halve(signal):
    count = len(signal) // 4 * 4
    return np.fft.irfft(np.fft.rfft(signal[:count])[: count // 4 + 1], count // 2) / 2


def driving(src, folder):
    own = folder / "driving"
    skid = src.load("tyres")
    save(own, "tyres", level(band(skid, 120), -19))
    # Pads and tyres under hard braking: the same rubber, slower and without its howl.
    rub = ring_loop(np.tile(speed(skid, 0.62), 2), 0.2, 2.4)
    save(own, "brakes", level(shape(rub, lambda f: (f**2 / (f**2 + 180.0**2))
                                    / (1 + (f / 1500) ** 4)), -21))
    save(own, "wind", level(ring_loop(src.load("wind"), 0.2, 4.6), -22))
    jet = ring_loop(src.load("jet"), 0.3, 3.0, 0.9)
    jet = shape(jet, lambda f: (f**2 / (f**2 + 90.0**2)) * (1 + 3 / (1 + (900 / np.maximum(f, 1)) ** 2)))
    save(own, "nitro", level(jet, -18))
    rush = jet[: int(0.8 * RATE)] * np.exp(-np.arange(int(0.8 * RATE)) / RATE / 0.22)
    save(own, "nitro_start", loud(mix(0.8, (rush, 0, 1.0), (speed(src.load("crash/07"), 0.7), 0, 0.35)), -13))


def impacts(src, folder):
    own = folder / "impacts"
    crash = {n: hit(src.load(f"crash/{n:02d}")) for n in range(1, 13)}
    roll, scratch = src.load("crash/scrap"), src.load("crash/screech")
    glass = [hit(src.load(f"glass/{n}"), 1.1, fade=0.5) for n in ("a", "b", "c")]
    water = src.load("water")

    def rub(at, length, factor=1.0):
        return speed(cut(scratch, at, length * factor, 0.03, 0.12), factor)

    takes = {
        # Paint on paint, hardly any weight.
        "touch": [mix(0.40, (band(crash[n], 160, 3200), 0, 1.0), (rub(at, 0.32), 0.02, 0.35))
                  for n, at in ((1, 0.25), (2, 0.95), (3, 1.75))],
        # Flank against flank: a blow that drags on.
        "swipe": [mix(0.75, (crash[n], 0, 1.0), (rub(at, 0.6), 0.04, 0.55))
                  for n, at in ((9, 0.2), (10, 1.6), (12, 2.0))],
        # Nose into tail: short and deep, without dragging.
        "ram": [mix(0.70, (speed(crash[n], 0.78), 0, 1.0), (crash[m], 0.02, 0.45))
                for n, m in ((4, 6), (5, 7), (6, 9))],
        # Along the rail: bare metal on metal.
        "graze": [band(rub(at, 0.7, 1.15), 500) for at in (0.1, 1.2, 2.2)],
        # Against the rail: a blow with the steel answering.
        "rail": [mix(1.1, (crash[n], 0, 1.0), (rub(at, 0.8, 1.1), 0.05, 0.6),
                     (speed(crash[m], 1.25), 0.13, 0.35))
                 for n, m, at in ((7, 10, 0.15), (11, 9, 1.1), (8, 12, 2.05))],
        # Two cars destroy each other: heavy blow, glass, then the roll.
        "wreck_car": [mix(2.1, (speed(crash[n], 0.68), 0, 1.0), (crash[m], 0.015, 0.8),
                          (glass[k], 0.05, 0.45), (cut(roll, at, 1.7, 0.02, 0.7), 0.22, 0.65))
                      for n, m, k, at in ((8, 11, 0, 0.35), (11, 12, 1, 1.25), (6, 8, 2, 1.85))],
        # Into the rail at full force: the blow, then steel tearing along the car.
        "wreck_rail": [mix(2.1, (speed(crash[n], 0.72), 0, 1.0), (rub(at, 1.1, 0.8), 0.03, 0.75),
                           (cut(roll, start, 1.6, 0.02, 0.7), 0.30, 0.6), (glass[k], 0.08, 0.25))
                       for n, at, start, k in ((11, 0.1, 0.9, 1), (7, 1.5, 1.6, 2), (8, 2.0, 0.2, 0))],
        # Through the rail and down: tearing steel, a drop, the blow in the surf.
        "wreck_edge": [mix(2.9, (speed(crash[n], 0.72), 0, 1.0), (rub(at, 0.9, 0.85), 0.04, 0.8),
                           (glass[k], 0.10, 0.2), (band(speed(crash[8], 0.55), None, 900), 1.35, 0.6),
                           (speed(water, 0.72), 1.42, 0.6))
                       for n, at, k in ((11, 0.1, 2), (8, 2.0, 0))],
    }
    target = {"touch": -17, "swipe": -12, "ram": -11, "graze": -16, "rail": -11}
    for kind, sounds in takes.items():
        for index, sound in enumerate(sounds):
            save(own, f"{kind}_{index + 1}", loud(sound, target.get(kind, -9)))


def save(folder, name, signal, rate=RATE):
    folder.mkdir(parents=True, exist_ok=True)
    data = np.round(np.clip(signal, -1, 1) * 32767).astype("<i2")
    with wave.open(str(folder / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(data.tobytes())


def main():
    src = Sources(Path(sys.argv[1]))
    folder = Path(sys.argv[2]) / "vehicles/sounds"
    engines(src, folder)
    driving(src, folder)
    impacts(src, folder)


if __name__ == "__main__":
    main()
