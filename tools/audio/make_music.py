#!/usr/bin/env python3
"""Compose and render the soundtrack of the Pacific coast: instrumental electronic chillout.

Usage: make_music.py dusk <target.ogg>

Warm pads, a round bass and slow swells of surf belong to the dusk over the cliffs.

Everything is synthesised here from sine, saw and noise. Tails that run past the end are
wrapped to the start, so the loop has no seam."""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
BARS = 64
TAU = 2 * np.pi

# D dorian and its relatives. Two bars per chord, eight bars per round.
ROUND_A = [
    (38, [57, 60, 64, 65]),  # Dm9
    (34, [57, 60, 62, 65]),  # Bb maj9
    (41, [57, 60, 64, 67]),  # F maj9
    (36, [55, 59, 62, 64]),  # C maj9
]
ROUND_B = [
    (43, [58, 62, 65, 69]),  # Gm9
    (45, [55, 60, 64, 67]),  # Am7
    (34, [57, 60, 62, 65]),  # Bb maj9
    (36, [55, 60, 62, 67]),  # C sus
]
# Section of eight bars: chords and which parts play.
FORM = [
    (ROUND_A, "pad arp bass kick hats kit"),
    (ROUND_A, "pad arp bass kick hats clap kit keys"),
    (ROUND_B, "pad arp bass kick hats clap kit keys lead1"),
    (ROUND_A, "pad keys lead2 rim shaker"),
    (ROUND_A, "pad arp bass kick hats clap kit keys lead2"),
    (ROUND_B, "pad arp bass kick hats clap kit keys lead1"),
    (ROUND_A, "pad arp hats rim shaker"),
    (ROUND_A, "pad arp bass kick hats kit"),
]


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def place(track, sound, bar, step, gain=1.0, pan=0.0):
    """Add a mono sound at a place in the loop. What runs over the end comes round again."""
    index = (int((bar * 16 + step) * STEP * RATE) + np.arange(len(sound))) % TOTAL
    angle = (pan + 1) * np.pi / 4
    track[0][index] += sound * gain * np.cos(angle)
    track[1][index] += sound * gain * np.sin(angle)


def ramp(count, attack, release):
    env = np.ones(count)
    a, r = int(attack * RATE), int(release * RATE)
    env[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    env[count - r :] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return env


def pad(note, length, side):
    """Soft detuned saws. Each partial follows a slowly opening filter."""
    count = int((length + 1.6) * RATE)
    t = np.arange(count) / RATE
    cutoff = 520 + 620 * np.sin(np.pi * np.minimum(t / (length + 1.6), 1)) ** 2
    out = np.zeros(count)
    for cents in (-7, 0, 8):
        base = hz(note) * 2 ** ((cents + side * 3) / 1200)
        phase = rng.uniform(0, TAU)
        for k in range(1, 15):
            if base * k > 5000:
                break
            out += np.sin(TAU * base * k * t + phase * k) / k / (1 + (base * k / cutoff) ** 3)
    return out * ramp(count, 1.1, 1.6) / 3


def pluck(note, velocity):
    t = np.arange(int(0.55 * RATE)) / RATE
    out = np.zeros(len(t))
    for k in range(1, 9):
        out += np.sin(TAU * hz(note) * k * t) / k * np.exp(-t * (6 + 5.5 * k / velocity))
    return out * np.minimum(t / 0.003, 1)


def keys(note, length):
    """An electric piano: a sine bent by a second one that fades quickly."""
    t = np.arange(int((length + 0.8) * RATE)) / RATE
    f = hz(note)
    bell = 0.35 * np.exp(-t * 14) * np.sin(TAU * f * 14 * t)
    body = np.sin(TAU * f * t + (1.3 * np.exp(-t * 3.2) + 0.15) * np.sin(TAU * f * t) + bell)
    return body * np.exp(-t * 1.5) * ramp(len(t), 0.004, 0.5)


def bass(note, length):
    t = np.arange(int(length * RATE)) / RATE
    f = hz(note)
    out = 1.15 * np.sin(TAU * f * t) + 0.45 * np.sin(TAU * 2 * f * t) * np.exp(-t * 5)
    out += 0.14 * np.sin(TAU * 3 * f * t) * np.exp(-t * 9)
    return np.tanh(out * 1.2) * ramp(len(t), 0.006, 0.05)


def lead(note, length, before):
    """A round, slightly breathing voice that glides in from the note before."""
    count = int((length + 0.35) * RATE)
    t = np.arange(count) / RATE
    glide = (before - note) * np.exp(-t / 0.045)
    vibrato = 0.10 * np.minimum(t / 0.6, 1) * np.sin(TAU * 4.8 * t)
    phase = TAU * np.cumsum(hz(note) * 2 ** ((glide + vibrato) / 12)) / RATE
    out = np.sin(phase) + 0.22 * np.sin(2 * phase) + 0.10 * np.sin(3 * phase)
    return out * ramp(count, 0.05, 0.35)


def filtered(signal, low, high):
    return sosfilt(butter(2, [low, high], "band", fs=RATE, output="sos"), signal)


def drums():
    t = np.arange(int(0.42 * RATE)) / RATE
    phase = TAU * np.cumsum(47 + 95 * np.exp(-t * 34)) / RATE
    kick = np.sin(phase) * np.exp(-t * 8.5) * ramp(len(t), 0.001, 0.08)
    t = np.arange(int(0.30 * RATE)) / RATE
    burst = sum(np.where(t >= d, np.exp(-np.maximum(t - d, 0) * k), 0)
                for d, k in ((0, 160), (0.011, 160), (0.023, 19)))
    clap = filtered(rng.standard_normal(len(t)), 850, 5200) * burst * ramp(len(t), 0.001, 0.05)
    # A soft snare with a tuned body for the broken beat between the claps.
    t = np.arange(int(0.24 * RATE)) / RATE
    body = np.sin(TAU * (185 * t + 1.1 * np.exp(-t * 60))) * np.exp(-t * 26)
    wires = filtered(rng.standard_normal(len(t)), 1300, 7500) * np.exp(-t * 21)
    snare = (body * 0.7 + wires * 0.8) * ramp(len(t), 0.001, 0.05)
    hats = []
    for decay in (70, 62, 78, 17):
        t = np.arange(int(0.22 * RATE)) / RATE
        hat = filtered(rng.standard_normal(len(t)), 6500, 14000) * np.exp(-t * decay)
        hats.append(hat * ramp(len(t), 0.001, 0.03))
    return kick, clap, snare, hats


def light_kit():
    """Shaker, rim and three toms. Their own noise keeps the rest of the piece unchanged."""
    grain = np.random.default_rng(94)
    t = np.arange(int(0.11 * RATE)) / RATE
    swell = np.minimum(t / 0.022, 1) * np.exp(-np.maximum(t - 0.022, 0) * 42)
    shaker = filtered(grain.standard_normal(len(t)), 4200, 11000) * swell * ramp(len(t), 0.001, 0.02)
    t = np.arange(int(0.09 * RATE)) / RATE
    rim = (np.sin(TAU * 1720 * t) + 0.6 * np.sin(TAU * 830 * t)) * np.exp(-t * 95)
    rim += filtered(grain.standard_normal(len(t)), 1500, 6000) * np.exp(-t * 160) * 0.5
    toms = []
    for base in (165, 125, 92):
        t = np.arange(int(0.34 * RATE)) / RATE
        phase = TAU * np.cumsum(base * (1 + 0.45 * np.exp(-t * 26))) / RATE
        skin = filtered(grain.standard_normal(len(t)), 300, 2500) * np.exp(-t * 45) * 0.25
        toms.append((np.sin(phase) * np.exp(-t * 11) + skin) * ramp(len(t), 0.001, 0.08))
    return shaker, rim, toms


LEAD_1 = [(0, 6, 74), (6, 4, 77), (10, 6, 76), (18, 10, 72), (32, 6, 74), (38, 4, 72),
          (42, 14, 69), (64, 6, 77), (70, 4, 76), (74, 10, 74), (86, 8, 72), (96, 6, 74),
          (102, 4, 76), (106, 18, 79)]
LEAD_2 = [(4, 8, 81), (12, 4, 79), (16, 12, 76), (36, 8, 77), (44, 4, 76), (48, 12, 74),
          (68, 8, 79), (76, 4, 77), (80, 12, 76), (100, 6, 74), (106, 6, 72), (112, 14, 74)]
ARP = [0, 2, 1, 3, 2, 0, 3, 1, 0, 3, 2, 1, 3, 2, 0, 1]
GROOVE = [(0, 3.5, 0), (6, 1.6, 0), (10, 2.6, 0), (14, 1.6, 12)]


DUSK = dict(bpm=94, form=FORM, lead1=LEAD_1, lead2=LEAD_2, arp=ARP, groove=GROOVE, seed=22,
            air=(650, 1.1, 18, 0.026), arp_up=12, level=dict())

PIECES = dict(dusk=DUSK)


def choose(name):
    """Tempo, length and random stream of a piece. Every instrument reads them."""
    global PIECE, STEP, TOTAL, rng
    PIECE = PIECES[name]
    STEP = 60 / PIECE["bpm"] / 4
    TOTAL = round(BARS * 16 * STEP * RATE)
    rng = np.random.default_rng(PIECE["seed"])


def swing(step):
    return step + (0.22 if step % 2 else 0.0)


def reverb(track, length, dark, seed):
    noise = np.random.default_rng(seed)
    count = int(length * RATE)
    t = np.arange(count) / RATE
    wet = []
    for channel in track:
        tail = filtered(noise.standard_normal(count), 180, dark) * np.exp(-t * 6.0 / length)
        tail[: int(0.018 * RATE)] = 0
        tail /= np.sqrt(np.sum(tail**2))
        wet.append(np.fft.irfft(np.fft.rfft(channel) * np.fft.rfft(tail, TOTAL), TOTAL))
    return np.array(wet)


def echo(track, steps, feedback):
    """Echoes that change sides."""
    out = np.zeros_like(track)
    shift = int(steps * STEP * RATE)
    for turn in range(1, 6):
        moved = np.roll(track, shift * turn, axis=1)
        out += (moved[::-1] if turn % 2 else moved) * feedback**turn
    return out


def render():
    parts = {name: np.zeros((2, TOTAL)) for name in "pad arp keys lead bass kick clap snare hats extra".split()}
    kick, clap, snare, hats = drums()
    shaker, rim, toms = light_kit()
    pump = np.ones(TOTAL)
    t = np.arange(int(0.36 * RATE)) / RATE
    dip = 1 - 0.55 * np.exp(-t / 0.10) * np.cos(np.minimum(t / 0.36, 1) * np.pi / 2)
    before = 74
    for part, (chords, plays) in enumerate(PIECE["form"]):
        plays = plays.split()
        start = part * 8
        for index, (root, notes) in enumerate(chords):
            bar = start + index * 2
            for note in notes:
                for side in (-1, 1):
                    place(parts["pad"], pad(note, 32 * STEP, side), bar, 0, 0.5, side * 0.75)
            for inner in range(2):
                if "arp" in plays:
                    for step in range(16):
                        lift = PIECE["arp_up"] + 12 if step in (7, 13) else PIECE["arp_up"]
                        velocity = 1.0 if step % 4 == 0 else 0.62 + 0.12 * (step % 3)
                        note = notes[PIECE["arp"][(step + inner * 5) % 16]] + lift
                        place(parts["arp"], pluck(note, velocity), bar + inner, swing(step),
                              velocity * 0.5, 0.45 * np.sin(step * 1.7))
                if "bass" in plays:
                    for step, length, jump in PIECE["groove"]:
                        if root + jump < 50 or step != 14:
                            place(parts["bass"], bass(root + jump, length * STEP), bar + inner,
                                  swing(step), 0.9)
                if "kick" in plays:
                    beats = [0, 4, 8, 12] if part in (2, 4, 5) else [0, 7.22, 10]
                    for step in beats:
                        place(parts["kick"], kick, bar + inner, step, 1.0)
                        begin = int(((bar + inner) * 16 + step) * STEP * RATE)
                        span = (begin + np.arange(len(dip))) % TOTAL
                        pump[span] = np.minimum(pump[span], dip)
                if "clap" in plays:
                    place(parts["clap"], clap, bar + inner, 4, 0.5, 0.05)
                    place(parts["clap"], clap, bar + inner, 12, 0.5, -0.05)
                last = (bar + inner) % 8 == 7
                if "kit" in plays:
                    # A light broken beat: back beat, ghost notes and a small fill every
                    # fourth bar. Every eighth bar the toms lead into the next part.
                    ghosts = [(7, 0.34), (9, 0.24), (15, 0.30)]
                    if (bar + inner) % 4 == 3 and not last:
                        ghosts += [(13, 0.38), (14, 0.52), (15, 0.62)]
                    for step, force in ghosts:
                        place(parts["snare"], snare, bar + inner, swing(step), force, 0.12)
                    for step in (4, 12):
                        place(parts["snare"], snare, bar + inner, step, 0.8)
                    if last:
                        for step, tom in ((10, 0), (12, 0), (13, 1), (14, 1), (15, 2)):
                            place(parts["extra"], toms[tom], bar + inner, step, 0.75,
                                  0.35 - tom * 0.35)
                if "rim" in plays:
                    for step in (4, 10, 12):
                        place(parts["extra"], rim, bar + inner, swing(step),
                              0.30 if step == 10 else 0.42, 0.2)
                if "kit" in plays or "shaker" in plays:
                    for step in range(16):
                        place(parts["extra"], shaker, bar + inner, swing(step),
                              [0.30, 0.13, 0.22, 0.13][step % 4], -0.4)
                if "hats" in plays:
                    for step in range(16):
                        loud = [0.35, 0.16, 0.6, 0.2][step % 4] * rng.uniform(0.85, 1.1)
                        kind = 3 if step == 14 and inner else step % 3
                        place(parts["hats"], hats[kind], bar + inner, swing(step), loud * 0.5,
                              0.3 if step % 2 else -0.2)
            if "keys" in plays:
                for step, length in ((3, 5), (11, 4), (22, 7)):
                    for voice, note in enumerate(notes):
                        place(parts["keys"], keys(note, length * STEP), bar,
                              swing(step) + voice * 0.05, 0.28, -0.3 + voice * 0.2)
        for name, line in (("lead1", PIECE["lead1"]), ("lead2", PIECE["lead2"])):
            if name in plays:
                for step, length, note in line:
                    place(parts["lead"], lead(note, length * STEP * 0.95, before), start, step, 0.5)
                    before = note
    # Slow swells of filtered noise: surf below the cliff, or wind. Whole turns close the loop.
    tone, width, swells, amount = PIECE["air"]
    spectrum = np.fft.rfft(np.random.default_rng(5).standard_normal((2, TOTAL)))
    freq = np.fft.rfftfreq(TOTAL, 1 / RATE)
    surf = np.fft.irfft(spectrum * np.exp(-0.5 * (np.log2(np.maximum(freq, 1) / tone) / width) ** 2),
                        TOTAL)
    surf /= np.std(surf)
    surf *= 0.5 + 0.5 * np.sin(np.arange(TOTAL) / TOTAL * TAU * swells)

    dry = {name: track / max(np.abs(track).max(), 1e-9) for name, track in parts.items()}
    for name, factor in PIECE["level"].items():
        dry[name] = dry[name] * factor
    space = dry["pad"] * 0.35 + dry["arp"] * 0.30 + dry["keys"] * 0.35 + dry["lead"] * 0.35
    room = reverb(space + dry["clap"] * 0.10 + dry["snare"] * 0.05, 3.2, 4200, 7)
    soft = dry["pad"] * 0.42 + dry["arp"] * 0.20 + echo(dry["arp"], 3, 0.48) * 0.20
    soft += dry["keys"] * 0.26 + dry["lead"] * 0.22 + echo(dry["lead"], 6, 0.42) * 0.16
    soft += room * 0.55 + surf * amount
    mix = soft * pump + dry["bass"] * 0.47 * pump
    mix += dry["kick"] * 0.52 + dry["clap"] * 0.12 + dry["snare"] * 0.33
    mix += dry["hats"] * 0.20 + dry["extra"] * 0.36
    # Low end to the middle, no rumble, and a gentle rounding of the peaks.
    middle, side = (mix[0] + mix[1]) / 2, (mix[0] - mix[1]) / 2
    keep = freq**4 / (freq**4 + 28.0**4)
    middle = np.fft.irfft(np.fft.rfft(middle) * keep, TOTAL)
    side = np.fft.irfft(np.fft.rfft(side) * freq**4 / (freq**4 + 160.0**4), TOTAL)
    mix = np.array([middle + side, middle - side])
    mix *= 10 ** (-17 / 20) / np.sqrt(np.mean(mix**2))
    return np.tanh(mix * 1.15) / 1.15


def main():
    choose(sys.argv[1])
    target = Path(sys.argv[2])
    target.parent.mkdir(parents=True, exist_ok=True)
    mix = render()
    mix = mix * min(1.0, 0.84 / np.abs(mix).max())
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "music.wav"
        with wave.open(str(source), "wb") as file:
            file.setnchannels(2)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(np.round(mix.T * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", source, "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", "4", target], check=True)
    print(f"{target.name}: {TOTAL / RATE:.2f} s, {target.stat().st_size / 1e6:.2f} MB, "
          f"peak {np.abs(mix).max():.2f}")


if __name__ == "__main__":
    main()
