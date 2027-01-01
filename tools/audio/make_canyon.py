#!/usr/bin/env python3
"""Canyon Heat: heavy metal for the Red Canyon. Two electric guitars tuned down to C sharp,
bass and drums at 156 BPM, with a lonely western melody before it breaks loose."""
import sys

import numpy as np

from band import Kit, Strings, amplifier, around, press, shelf
from studio import RATE, TAU, Loop, high_pass, low_pass, save

STEPS = 16
STEP_S = 60 / 156 / 4
ROOT = 37
GUITAR = ["db2", "e2", "gb2", "a2", "c3", "eb3", "gb3", "a3", "c4", "eb4", "gb4", "a4", "c5", "eb5", "gb5", "a5"]
BASS = ["db2", "e2", "gb2", "a2", "c3", "eb3", "gb3", "a3"]
TWANG = [n + o for o in "345" for n in ("gb", "g", "ab", "a", "bb", "b")] + ["c4", "db4", "d4", "eb4", "e4", "f4", "c5", "db5", "d5", "eb5", "e5", "f5"]
SONG = ["DUST", "RIFF", "CHORUS", "HAMMER", "CHORUS", "BREAK", "RIDE", "SOLO", "CHORUS", "RIFF"]

# A dot rests, m is a muted stroke on the lowest string, M one that is hit harder.
# (step, length, half tones above the lowest string) are power chords.
RIFF = [("m.mmm.mmm.mmm.mm", []), ("m.mmm.mm........", [(8, 4, 3), (12, 4, 5)]),
        ("m.mmm.mmm.mmm.mm", []), ("m.mmm.mm........", [(8, 3, 6), (11, 3, 5), (14, 2, 1)])]
HAMMER = [("M..mM..mM..mM.mm", []), ("M..mM..m........", [(8, 2, 8), (10, 2, 7), (12, 4, 3)]),
          ("M..mM..mM..mM.mm", []), ("M..m............", [(4, 4, 1), (8, 4, 3), (12, 4, 1)])]
BREAK = [("M..m..M...m.mm..", []), ("M..m..M.........", [(8, 8, 1)]),
         ("M..m..M...m.mm..", []), ("M..m............", [(6, 2, 6), (8, 8, 5)])]
CHORDS = [0, 8, 3, 10, 5, 8, 10, 7]
MELODY = [[(0, 6, 68), (6, 2, 73), (8, 6, 76), (14, 2, 75)], [(0, 8, 73), (8, 4, 71), (12, 4, 69)],
          [(0, 6, 71), (6, 2, 76), (8, 8, 80)], [(0, 8, 78), (8, 4, 75), (12, 4, 71)],
          [(0, 6, 73), (6, 2, 78), (8, 6, 81), (14, 2, 80)], [(0, 8, 76), (8, 4, 73), (12, 4, 76)],
          [(0, 8, 78), (8, 4, 80), (12, 4, 83)], [(0, 12, 80), (12, 2, 78), (14, 2, 75)]]
LONELY = [[(0, 8, 61), (8, 4, 64), (12, 4, 63)], [(0, 12, 61), (12, 4, 56)], [(0, 8, 57), (8, 4, 61), (12, 4, 64)],
          [(0, 16, 63)], [(0, 8, 66), (8, 4, 64), (12, 4, 63)], [(0, 8, 64), (8, 8, 61)],
          [(0, 8, 60), (8, 8, 63)], [(0, 14, 61)]]
LONELY_CHORDS = [0, 0, 8, 7, 5, 8, 7, 0]
# The tones of each chord for the fast runs: minor on 0 and 5, major elsewhere.
RUN = [0, 1, 2, 3, 4, 5, 4, 3, 2, 3, 4, 5, 6, 5, 4, 3]


def chord_tones(up, low=61):
    third = 3 if up in (0, 5) else 4
    tones = [37 + up + 12 * octave + tone for octave in range(1, 6) for tone in (0, third, 7)]
    return [tone for tone in tones if tone >= low]


def near_third(note):
    """The second voice of the lead, a third below in the key of C sharp minor."""
    scale = [1, 3, 4, 6, 8, 9, 11, 0]
    return note - 3 if (note - 3) % 12 in scale else note - 4


def main():
    bars = 8 * len(SONG)
    loop = Loop(bars, STEPS, STEP_S, 1881)
    left, right = (Strings(loop, "guitar", "notes/{note}_f_rr{take}.wav", GUITAR, 3) for _ in range(2))
    lead, second = (Strings(loop, "guitar", "notes/{note}_f_rr{take}.wav", GUITAR, 3) for _ in range(2))
    bass = Strings(loop, "bass", "sustain/{note}_f_rr{take}.wav", BASS, 4, -12)
    twang = Strings(loop, "twang", "Samples/green/ord/twang_{note}_f_rr{take}.wav", TWANG, 4, -12)
    kit = Kit(loop)
    right.turn = 1

    def power(bar, step, length, up, full=False):
        notes = [ROOT + up, ROOT + up + 7, ROOT + up + 12] if full or up else [ROOT, ROOT + 7, ROOT + 12]
        for guitar in (left, right):
            guitar.play(bar, step, length, notes, 0.8)
        bass.play(bar, step, length, [ROOT + up - 12], 1.0)

    def chug(bar, pattern, loud=1.0):
        for step, sign in enumerate(pattern):
            if sign in "mM":
                hard = sign == "M"
                for guitar in (left, right):
                    guitar.play(bar, step, 2, [ROOT, ROOT + 7] if hard else [ROOT], loud, 10.0 if hard else 20.0)
                bass.play(bar, step, 2, [ROOT - 12], 0.9, 6.0)

    def kick(bar, steps, loud=1.0):
        for index, step in enumerate(steps):
            kit.hit("kick", "KdrumL" if index % 2 else "KdrumR", bar, step, loud, (21, 22, 23), 0.5)

    def snare(bar, steps, loud=1.0):
        for step in steps:
            kit.hit("snare", "Snare", bar, step, loud, (50, 52, 54, 55), 0.9)

    def crash(bar, step, piece="CrashL", loud=1.0):
        kit.hit("crash", piece, bar, step, loud, (7, 8, 9), 3.2)

    def fill(bar, first=8):
        drums = ["Snare", "Snare", "Tom1", "Tom1", "Tom2", "Tom2", "Tom3", "Tom4"]
        for step in range(first, 16):
            piece = drums[(step - first) * len(drums) // (16 - first)]
            if piece == "Snare":
                snare(bar, [step], 0.9)
            else:
                kit.hit("toms", piece, bar, step, 1.0, (7, 8, 9), 1.4, 0.0, {"Tom1": -0.5, "Tom2": -0.1, "Tom3": 0.3, "Tom4": 0.6}[piece])
        kick(bar, range(first, 16, 2), 0.8)

    for section, name in enumerate(SONG):
        for inner in range(8):
            bar = section * 8 + inner
            last = inner == 7
            if inner == 0 and name != "RIDE":
                crash(bar, 0, "CrashR")
            if name in ("RIFF", "HAMMER", "BREAK"):
                pattern, chords = {"RIFF": RIFF, "HAMMER": HAMMER, "BREAK": BREAK}[name][inner % 4]
                chug(bar, pattern)
                for step, length, up in chords:
                    power(bar, step, length, up)
                hits = [step for step, sign in enumerate(pattern) if sign in "mM"] + [step for step, _, _ in chords]
                if name == "RIFF":
                    # Both feet follow the gallop of the guitars.
                    kick(bar, hits)
                    for step in range(0, 16, 2):
                        kit.hit("hats", "HihatOpen" if step % 4 == 0 else "HihatClosed", bar, step, 1.0 if step % 4 == 0 else 0.7, (15, 16, 17), 0.6)
                elif name == "HAMMER":
                    kick(bar, range(0, 16, 1) if inner % 4 == 2 else hits, 0.9)
                    for step in range(0, 16, 4):
                        kit.hit("ride", "RideLBell", bar, step, 1.0, (2, 3), 2.0)
                else:
                    kick(bar, hits)
                    for step in range(0, 16, 4):
                        crash(bar, step, "China", 0.8)
                back = (8,) if name == "BREAK" else (4, 12)
                snare(bar, [step for step in back if not (last and step >= 8)])
                if last:
                    fill(bar)
                elif inner == 3:
                    crash(bar, 12)
            elif name == "CHORUS":
                up = CHORDS[inner]
                power(bar, 0, 10, up, True)
                power(bar, 10, 2, up, True)
                power(bar, 12, 4, up, True)
                for step, length, note in MELODY[inner]:
                    lead.play(bar, step, length, [note], 1.0, 0.0, -1.0 if length >= 6 else 0.0)
                    if section > 2:
                        second.play(bar, step, length, [near_third(note)], 1.0, 0.0, -1.0 if length >= 6 else 0.0)
                kick(bar, (0, 2, 6, 8, 10, 14) if inner % 2 == 0 else (0, 2, 3, 6, 8, 10, 11, 14))
                snare(bar, (4, 12) if not last else (4,))
                crash(bar, 0, "CrashL" if inner % 2 else "CrashR")
                for step in range(0, 16, 4):
                    kit.hit("ride", "RideR", bar, step, 1.0, (7, 8, 9), 2.4)
                if last:
                    fill(bar)
            elif name in ("DUST", "RIDE"):
                for step, length, note in LONELY[inner]:
                    twang.play(bar, step, length, [note], 1.0, 0.0, -0.6 if length >= 8 else 0.0)
                up = LONELY_CHORDS[inner]
                if name == "DUST":
                    for guitar in (left, right):
                        guitar.play(bar, 0, 16, [ROOT + up, ROOT + up + 7], 0.16 + 0.05 * inner)
                    bass.play(bar, 0, 16, [ROOT + up - 12], 0.8)
                    for step in (0, 6, 8):
                        kit.hit("toms", "Tom4", bar, step, 0.8, (8, 9, 10), 1.4, 0.0, 0.4)
                    kick(bar, (0, 8), 0.8)
                else:
                    for step in range(16):
                        if step % 4 != 1:
                            for guitar in (left, right):
                                guitar.play(bar, step, 2, [ROOT + up], 0.8, 18.0)
                            bass.play(bar, step, 2, [ROOT + up - 12], 0.9, 5.0)
                    kick(bar, [step for step in range(16) if step % 4 != 1], 0.9)
                    for step in range(0, 16, 2):
                        kit.hit("hats", "HihatClosed", bar, step, 1.0 if step % 4 == 0 else 0.6, (18, 19, 20), 0.5)
                    snare(bar, (4, 12) if not last else (4,))
                if last:
                    fill(bar, 8 if name == "RIDE" else 4)
            else:  # SOLO
                up = CHORDS[inner]
                tones = chord_tones(up, 64)
                if inner in (3, 7):
                    for step, length, note in MELODY[inner]:
                        lead.play(bar, step, length, [note + (0 if note > 76 else 12)], 1.0, 0.0, -2.0)
                        second.play(bar, step, length, [near_third(note + (0 if note > 76 else 12))], 1.0, 0.0, -2.0)
                else:
                    for step in range(16):
                        lead.play(bar, step, 1, [tones[RUN[step]]], 1.0 if step % 4 == 0 else 0.8)
                        second.play(bar, step, 1, [tones[max(0, RUN[step] - 1)]], 1.0 if step % 4 == 0 else 0.8)
                for step in range(16):
                    if step in (0, 8):
                        power(bar, step, 2, up, True)
                    elif step % 2 == 0 or step % 8 == 7:
                        for guitar in (left, right):
                            guitar.play(bar, step, 2, [ROOT + up], 0.8, 18.0)
                        bass.play(bar, step, 2, [ROOT + up - 12], 0.9, 5.0)
                kick(bar, range(16), 0.8)
                snare(bar, (4, 12) if not last else (4,))
                for step in range(0, 16, 4):
                    kit.hit("ride", "RideLBell", bar, step, 1.0, (2, 3), 2.0)
                if inner % 2 == 0:
                    crash(bar, 0)
                if last:
                    fill(bar)

    level = loop.level
    for name, guitar, pan, gain, late in (("walls", left, -0.95, 13.0, 0.0), ("walls", right, 0.95, 11.0, 0.006)):
        loop.put(name, amplifier(guitar.render(late), gain * 0.25), 0, 0, 1.0, pan)
    loop.put("lead", amplifier(lead.render(), 2.2, 5200.0, 180.0), 0, 0, 1.0, -0.25)
    loop.put("lead", amplifier(second.render(0.008), 2.2, 5200.0, 180.0), 0, 0, 0.8, 0.35)
    low = bass.render()
    loop.put("bass", press(around(lambda part: low_pass(part, 900), low), 2.5) + 0.35 * amplifier(low, 1.5, 3200.0, 250.0), 0, 0)
    clock = np.arange(loop.total) / RATE
    turns = round(loop.total / RATE * 6.2)
    tremolo = 0.70 + 0.30 * np.sin(TAU * turns * clock / (loop.total / RATE))
    loop.put("twang", around(lambda part: high_pass(part, 120), twang.render()) * tremolo, 0, 0, 1.0, 0.1)

    solo, lonely = level("lead", 0.105), level("twang", 0.135)
    drums = press(level("kick", 0.20), 2.5) + press(level("snare", 0.17), 2.0) + level("toms", 0.16)
    drums += level("crash", 0.060) + level("ride", 0.032) + level("hats", 0.040)
    mix = level("walls", 0.135) + level("bass", 0.125) + solo + lonely + drums
    hall = loop.room(level("snare", 0.10) + level("toms", 0.07) + solo * 0.7 + lonely, 1.9, 300, 5200, 11, 0.025)
    canyon = loop.echo(solo * 0.7 + lonely, 3 * STEP_S, 0.42, 5, 2600)
    mix = mix + hall * 0.30 + canyon * 0.45
    save(loop.finish(np.array([shelf(side, 90, 1.25) for side in mix])), sys.argv[1])


if __name__ == "__main__":
    main()
