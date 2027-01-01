#!/usr/bin/env python3
"""Alpine Morning: a fast electronic beat with a concert grand for the Alpine Pass. Drum and
bass at 172 BPM in D minor. The piano carries everything, guitars join for the last climb."""
import sys

import numpy as np

from band import Kit, Piano, Strings, amplifier, around, follow, press, shelf
from studio import RATE, TAU, Loop, high_pass, low_pass, save, seconds

STEPS = 16
STEP_S = 60 / 172 / 4
BASS = ["db2", "e2", "gb2", "a2", "c3", "eb3", "gb3", "a3"]
GUITAR = ["db2", "e2", "gb2", "a2", "c3", "eb3", "gb3", "a3"]
SONG = ["ALONE", "RISE", "DROP", "FLIGHT", "STILL", "RISE", "DROP", "SUMMIT", "SUMMIT"]
# Lowest note, then the tones of the chord above the middle of the keyboard.
CHORDS = [(38, (62, 65, 69, 74)), (34, (62, 65, 70, 74)), (41, (60, 65, 69, 72)), (36, (60, 64, 67, 72)),
          (43, (62, 67, 70, 74)), (34, (62, 65, 70, 77)), (41, (60, 65, 69, 77)), (33, (61, 64, 69, 73))]
MELODY = [[(0, 3, 81), (3, 3, 77), (6, 2, 74), (8, 4, 76), (12, 4, 77)], [(0, 6, 74), (6, 2, 77), (8, 8, 82)],
          [(0, 3, 81), (3, 3, 77), (6, 2, 72), (8, 4, 77), (12, 4, 79)], [(0, 12, 76), (12, 4, 79)],
          [(0, 3, 82), (3, 3, 79), (6, 2, 74), (8, 4, 79), (12, 4, 81)], [(0, 6, 77), (6, 2, 82), (8, 8, 86)],
          [(0, 3, 84), (3, 3, 81), (6, 2, 77), (8, 4, 81), (12, 4, 84)], [(0, 8, 81), (8, 4, 79), (12, 4, 76)]]
# The second theme answers off the beat.
ANSWER = [[(2, 2, 77), (4, 4, 81), (8, 2, 79), (10, 6, 77)], [(2, 2, 74), (4, 4, 77), (8, 8, 74)],
          [(2, 2, 77), (4, 4, 81), (8, 2, 84), (10, 6, 81)], [(2, 2, 79), (4, 8, 76), (12, 4, 72)],
          [(2, 2, 79), (4, 4, 82), (8, 2, 81), (10, 6, 79)], [(2, 2, 77), (4, 4, 82), (8, 8, 86)],
          [(2, 2, 84), (4, 4, 89), (8, 2, 88), (10, 6, 84)], [(0, 6, 85), (6, 2, 88), (8, 8, 81)]]
# Which tone of the chord the right hand takes, three against four.
WAVES = [0, 2, 3, 1, 2, 3, 0, 2, 3, 1, 2, 3, 0, 2, 3, 2]


def thump(length=0.34):
    """An electronic bass drum: a tone that falls."""
    t = seconds(length)
    phase = TAU * np.cumsum(49 + 190 * np.exp(-t * 48)) / RATE
    click = np.exp(-t * 900) * 0.5
    return np.tanh((np.sin(phase) * np.exp(-t * 10) + click) * 1.8)


def main():
    loop = Loop(8 * len(SONG), STEPS, STEP_S, 2377)
    piano, kit = Piano(loop), Kit(loop, 0.22)
    bass = Strings(loop, "bass", "sustain/{note}_f_rr{take}.wav", BASS, 4, -12)
    left, right = (Strings(loop, "guitar", "notes/{note}_f_rr{take}.wav", GUITAR, 3) for _ in range(2))
    right.turn = 1
    beat = thump()
    kicks = []

    def deep(bar, step, length, note):
        """A plain deep tone below the bass guitar. It is felt more than heard."""
        note += 12 if note < 31 else 0
        t = seconds(length * STEP_S)
        loop.put("deep", np.sin(TAU * 440 * 2 ** ((note - 69) / 12) * t) * np.minimum(1, t / 0.006)
                 * np.minimum(1, (t[-1] - t) / 0.02), bar, step)

    def drums(bar, half=False, full=True, last=False):
        low, back = ((0, 10), (8,)) if half else ((0, 10) if bar % 2 == 0 else (0, 6, 10), (4, 12))
        for step in low:
            loop.put("kick", beat, bar, step)
            kicks.append(bar * STEPS + step)
        for step in back:
            if last and step == 12:
                continue
            kit.hit("snare", "Snare", bar, step, 1.0, (50, 52, 54, 55), 0.7, 2.0)
        if full:
            for step, loud in ((7, 0.16), (9, 0.22), (15, 0.16)):
                kit.hit("snare", "Snare", bar, step, loud, (20, 22, 24), 0.3, 3.0)
        for step in range(0, 16, 1 if full else 2):
            if step in low and full:
                continue
            kit.hit("hats", "HihatClosed", bar, step, {0: 1.0, 2: 0.75}.get(step % 4, 0.35), (16, 17, 18, 19), 0.28, 1.5, 0.3)
        if full:
            for step in range(2, 16, 4):
                kit.hit("ride", "RideR", bar, step, 1.0, (5, 6, 7), 0.9)
        if last:
            for step in range(8, 16):
                kit.hit("snare", "Snare", bar, step, 0.35 + 0.08 * (step - 8), (30, 34, 38, 42), 0.35, 2.0)

    for section, name in enumerate(SONG):
        climb = name == "SUMMIT"
        for inner in range(8):
            bar = section * 8 + inner
            last = inner == 7
            low, tones = CHORDS[inner]
            # The left hand: a low octave, and the fifth on the way up.
            if name in ("ALONE", "STILL"):
                piano.play("keys", bar, 0, 16, low, 0.55, -0.6)
                piano.play("keys", bar, 4, 12, low + 12, 0.42, -0.5)
                piano.play("keys", bar, 8, 8, low + 19 if low + 19 < 62 else low + 12, 0.38, -0.4)
            else:
                for step in (0, 6, 10) if inner % 2 == 0 else (0, 3, 6, 10, 14):
                    for note in (low, low + 12):
                        piano.play("keys", bar, step, 4, note, 0.82 if step == 0 else 0.6, -0.5)
            # The right hand: waves of sixteenths, or chords off the beat.
            if name in ("ALONE", "RISE", "STILL", "FLIGHT") or climb:
                for step in range(0, 16, 2 if name == "ALONE" and inner < 4 or name == "STILL" else 1):
                    swell = 0.5 + 0.5 * np.sin((inner * 16 + step) / 128 * np.pi)
                    loud = (0.34 if name in ("ALONE", "STILL") else 0.46) + 0.14 * swell + (0.12 if step % 3 == 0 else 0.0)
                    piano.play("waves", bar, step, 3, tones[WAVES[step]], loud, 0.3)
            if name in ("DROP", "SUMMIT"):
                for step in (0, 3, 6, 11, 14):
                    for note in tones:
                        piano.play("chords", bar, step, 2.2, note, 0.9 if step in (0, 6) else 0.7, 0.1)
            theme = {"ALONE": MELODY if inner >= 4 else None, "STILL": MELODY, "DROP": MELODY, "FLIGHT": ANSWER,
                     "SUMMIT": MELODY if section % 2 else ANSWER}.get(name)
            if theme:
                for step, length, note in theme[inner]:
                    loud = 0.62 if name in ("ALONE", "STILL") else 0.95
                    piano.play("melody", bar, step, length, note, loud, 0.2)
                    if name not in ("ALONE", "STILL"):
                        piano.play("melody", bar, step, length, note - 12 if note > 84 else note + 12, loud * 0.7, 0.4)
            if name == "RISE":
                drums(bar, half=inner < 4, full=False, last=last)
                bass.play(bar, 0, 16, [low - 12 if low > 40 else low], 0.7)
            elif name == "STILL" and inner >= 4:
                for step in range(0, 16, 4):
                    kit.hit("hats", "HihatClosed", bar, step, 0.5, (16, 17, 18, 19), 0.28, 1.5, 0.3)
            elif name in ("DROP", "FLIGHT", "SUMMIT"):
                drums(bar, last=last)
                root = low - 12 if low > 40 else low
                line = (0, 3, 6, 10, 13) if inner % 2 == 0 else (0, 3, 6, 8, 10, 14)
                for place, step in enumerate(line):
                    length = (line[place + 1] if place + 1 < len(line) else 16) - step
                    bass.play(bar, step, length, [root + (12 if step in (6, 14) else 0)], 1.0, 4.0)
                    deep(bar, step, length, root)
                if inner in (0, 4):
                    kit.hit("crash", "CrashR" if inner else "CrashL", bar, 0, 1.0, (7, 8, 9), 3.0)
            if climb:
                for guitar in (left, right):
                    guitar.play(bar, 0, 10, [low + 12 if low < 37 else low, (low + 12 if low < 37 else low) + 7], 0.9)
                    guitar.play(bar, 10, 6, [low + 12 if low < 37 else low, (low + 12 if low < 37 else low) + 7], 0.9)

    level = loop.level
    low = bass.render()
    loop.put("bass", press(around(lambda part: low_pass(part, 1400), low), 3.0) + 0.25 * amplifier(low, 1.2, 2800.0, 220.0), 0, 0)
    for guitar, pan, late in ((left, -0.95, 0.0), (right, 0.95, 0.007)):
        loop.put("walls", amplifier(guitar.render(late), 2.2, 3800.0), 0, 0, 1.0, pan)
    duck = follow(loop, kicks, 0.45)
    grand = level("keys", 0.085) + level("waves", 0.075) + level("chords", 0.090)
    song = level("melody", 0.110)
    # Alone the piano has to hold its own against the engines.
    clock = np.arange(loop.total) / loop.total * len(SONG)
    alone = sum(np.clip(6 * (0.5 - np.abs(clock - place - 0.5)) + 0.25, 0, 1) for place, name in enumerate(SONG) if name in ("ALONE", "STILL"))
    grand, song = ([shelf(side, 2200, 1.7, "high") for side in part] * (1 + 1.3 * alone) for part in (grand, song))
    beats = press(level("kick", 0.24), 2.0) + press(level("snare", 0.155), 2.0) + level("hats", 0.046)
    beats += level("ride", 0.024) + level("crash", 0.052)
    mix = (grand + song * 1.0) * (0.55 + 0.45 * duck) + (level("bass", 0.085) + level("deep", 0.075) + level("walls", 0.050)) * duck + beats
    hall = loop.room(np.array([around(lambda part: high_pass(part, 180), side) for side in grand * 0.8 + song]) + level("snare", 0.03), 2.8, 220, 6500, 17, 0.03)
    valley = loop.echo(song, 3 * STEP_S, 0.40, 5, 3200)
    mix = mix + hall * 0.34 * duck + valley * 0.40
    save(loop.finish(np.array([shelf(side, 80, 1.1) for side in mix])), sys.argv[1])


if __name__ == "__main__":
    main()
