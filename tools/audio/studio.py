"""Shared tools for the pieces and the wind: a loop to write into, rooms, and the final mix.
The instruments are in band.py."""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
TAU = 2 * np.pi


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def band(signal, low, high, order=2):
    return sosfilt(butter(order, [low, high], "band", fs=RATE, output="sos"), signal)


def low_pass(signal, high, order=2):
    return sosfilt(butter(order, high, "low", fs=RATE, output="sos"), signal)


def high_pass(signal, low, order=2):
    return sosfilt(butter(order, low, "high", fs=RATE, output="sos"), signal)


def seconds(length):
    return np.arange(int(length * RATE)) / RATE


def fades(count, attack, release):
    env = np.ones(count)
    a, r = max(1, int(attack * RATE)), max(1, int(release * RATE))
    env[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    env[count - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return env


class Loop:
    """A piece of fixed length whose end runs over into its start."""

    def __init__(self, bars, steps, step_s, seed):
        self.steps, self.step_s = steps, step_s
        self.total = round(bars * steps * step_s * RATE)
        self.rng = np.random.default_rng(seed)
        self.tracks = {}

    def put(self, name, sound, bar, step, gain=1.0, pan=0.0, late=0.0):
        track = self.tracks.setdefault(name, np.zeros((2, self.total)))
        first = int(((bar * self.steps + step) * self.step_s + late) * RATE)
        index = (first + np.arange(len(sound))) % self.total
        angle = (pan + 1) * np.pi / 4
        np.add.at(track[0], index, sound * gain * np.cos(angle))
        np.add.at(track[1], index, sound * gain * np.sin(angle))

    def level(self, name, loud):
        """A track at a given loudness, measured where it plays."""
        track = self.tracks[name]
        power = np.mean(track**2, axis=0)
        heard = power > power.max() * 1e-4
        return track * loud / np.sqrt(power[heard].mean())

    def room(self, track, length, low, high, seed, wait=0.02):
        noise = np.random.default_rng(seed)
        t = seconds(length)
        wet = []
        for channel in track:
            tail = band(noise.standard_normal(len(t)), low, high) * np.exp(-t * 6.0 / length)
            tail[: int(wait * RATE)] = 0
            tail /= np.sqrt(np.sum(tail**2))
            wet.append(np.fft.irfft(np.fft.rfft(channel) * np.fft.rfft(tail, self.total), self.total))
        return np.array(wet)

    def echo(self, track, delay_s, feedback, turns=5, dark=2600):
        out = np.zeros_like(track)
        moved = track
        for turn in range(1, turns + 1):
            moved = np.roll(moved, int(delay_s * RATE), axis=1)[::-1]
            moved = np.array([low_pass(channel, dark) for channel in moved])
            out += moved * feedback**turn
        return out

    def air(self, tone, width, swells, seed):
        """Wind that comes and goes in whole turns."""
        spectrum = np.fft.rfft(np.random.default_rng(seed).standard_normal((2, self.total)))
        freq = np.fft.rfftfreq(self.total, 1 / RATE)
        wind = np.fft.irfft(spectrum * np.exp(-0.5 * (np.log2(np.maximum(freq, 1) / tone) / width) ** 2), self.total)
        wave_ = 0.5 + 0.5 * np.sin(np.arange(self.total) / self.total * TAU * swells)
        return wind / np.std(wind) * wave_

    def finish(self, mix):
        """Bass to the middle, nothing below 30 Hz, soft peaks and a fixed loudness."""
        freq = np.fft.rfftfreq(self.total, 1 / RATE)
        middle, side = (mix[0] + mix[1]) / 2, (mix[0] - mix[1]) / 2
        middle = np.fft.irfft(np.fft.rfft(middle) * freq**4 / (freq**4 + 30.0**4), self.total)
        side = np.fft.irfft(np.fft.rfft(side) * freq**4 / (freq**4 + 170.0**4), self.total)
        mix = np.array([middle + side, middle - side])
        for _ in range(3):
            mix *= 10 ** (-17 / 20) / np.sqrt(np.mean(mix**2))
            mix = np.tanh(mix * 1.2) / 1.2
        return mix * min(1.0, 0.84 / np.abs(mix).max())


def save(mix, target):
    target = Path(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "music.wav"
        with wave.open(str(source), "wb") as file:
            file.setnchannels(2)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(np.round(mix.T * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", source, "-map_metadata", "-1", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "4", target], check=True)
    print(f"{target.name}: {mix.shape[1] / RATE:.2f} s, {target.stat().st_size / 1e6:.2f} MB, peak {np.abs(mix).max():.2f}")
