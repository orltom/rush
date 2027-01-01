"""Real instruments for the pieces in make_alpine.py and make_canyon.py: a grand piano, two
electric guitars, an electric bass and a drum kit. The recordings come from open libraries at
fixed commits, see instruments.json and docs/SOUND_CREDITS.md. They are fetched on demand."""
import hashlib
import json
import os
import re
import subprocess
import urllib.request
from functools import lru_cache
from pathlib import Path
from urllib.parse import quote

import numpy as np
from scipy.signal import butter, lfilter, resample_poly, sosfilt

from studio import RATE, band, fades, high_pass, low_pass

HERE = Path(__file__).parent
CACHE = Path(os.environ.get("PACIFIC_RUSH_SOURCES", "/tmp/pacific-rush-sources")) / "instruments"
LIST = HERE / "instruments.json"
LIBRARIES = json.loads(LIST.read_text())
NAMES = {"c": 0, "db": 1, "d": 2, "d#": 3, "eb": 3, "e": 4, "f": 5, "f#": 6, "gb": 6, "g": 7, "ab": 8, "a": 9, "bb": 10, "b": 11}


def number(name):
    """The note number of a name like gb3, with the middle C as c4."""
    letter, octave = re.fullmatch(r"([a-g][b#]?)(\d)", name.lower()).groups()
    return NAMES[letter] + 12 * (int(octave) + 1)


def fetch(library, path):
    """A file of a library, checked against the list. PIN=1 adds a new file to it."""
    entry = LIBRARIES[library]
    target = CACHE / library / path
    if not target.exists():
        target.parent.mkdir(parents=True, exist_ok=True)
        address = f"https://raw.githubusercontent.com/{entry['repo']}/{entry['commit']}/{quote(path)}"
        with urllib.request.urlopen(address) as reply:
            target.write_bytes(reply.read())
    found = hashlib.sha256(target.read_bytes()).hexdigest()
    if path not in entry["files"] and os.environ.get("PIN"):
        entry["files"][path] = found
        entry["files"] = dict(sorted(entry["files"].items()))
        LIST.write_text(json.dumps(LIBRARIES, indent=2) + "\n")
    if entry["files"].get(path) != found:
        raise SystemExit(f"{library}/{path} is not the listed file")
    return target


@lru_cache(None)
def recording(library, path, channels=1):
    """The sound from its start on. Silence in front would play it late."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", fetch(library, path), "-f", "f32le", "-ac", str(channels),
                          "-ar", str(RATE), "-"], check=True, capture_output=True).stdout
    sound = np.frombuffer(raw, "<f4").astype(float).reshape(-1, channels).T
    loud = np.abs(sound).max(axis=0)
    first = int(np.argmax(loud > loud.max() * 0.03))
    return sound[:, max(0, first - 60):]


def pitched(sound, semitones, length):
    """Play the recording faster or slower, like a sampler."""
    count = int(length * RATE)
    places = np.arange(count) * 2 ** (semitones / 12)
    source = np.arange(sound.shape[-1])
    return np.array([np.interp(places, source, channel, right=0.0) for channel in np.atleast_2d(sound)])


def measured(sound, near):
    """How many semitones the recording is off from the note it should be."""
    piece = sound[0][int(0.25 * RATE): int(1.25 * RATE)]
    size = 1 << 19
    spectrum = np.abs(np.fft.rfft(piece * np.hanning(len(piece)), size))
    freq = np.fft.rfftfreq(size, 1 / RATE)
    steps = np.linspace(-0.7, 0.7, 281)
    base = 440.0 * 2 ** ((near - 69 + steps) / 12)
    score = sum(np.interp(base * k, freq, spectrum) / np.sqrt(k) for k in range(1, 7))
    return steps[np.argmax(score)]


class Strings:
    """A guitar or a bass. One string set sounds at a time: a new note ends the one before."""

    def __init__(self, loop, library, pattern, notes, takes, sounding=0):
        self.loop, self.library, self.pattern, self.takes = loop, library, pattern, takes
        # Some libraries name the notes an octave above what is heard.
        self.notes = {number(name) + sounding: name for name in notes}
        self.events = []
        self.off = {}
        self.turn = 0

    def _source(self, note):
        near = min(self.notes, key=lambda have: (abs(have - note), have))
        name = self.notes[near]
        self.turn += 1
        path = self.pattern.format(note=name, take=self.turn % self.takes + 1)
        sound = recording(self.library, path)
        if name not in self.off:
            self.off[name] = measured(sound, near)
        return sound, note - near - self.off[name]

    def play(self, bar, step, length, notes, loud=1.0, mute=0.0, bend=0.0):
        """`mute` is how fast the palm stops the strings, 0 lets them ring."""
        self.events.append((bar * self.loop.steps + step, length, notes, loud, mute, bend))

    def render(self, late=0.0):
        out = np.zeros(self.loop.total)
        events = sorted(self.events, key=lambda event: event[0])
        for index, (at, length, notes, loud, mute, bend) in enumerate(events):
            following = events[(index + 1) % len(events)][0]
            if following <= at:
                following += self.loop.total / RATE / self.loop.step_s
            seconds = min(length, following - at) * self.loop.step_s
            count = int((seconds + 0.012) * RATE)
            time = np.arange(count) / RATE
            sound = np.zeros(count)
            for order, note in enumerate(notes):
                source, shift = self._source(note)
                glide = shift + bend * np.exp(-time * 14.0)
                if length >= 6 and mute == 0.0 and len(notes) == 1:
                    # The hand shakes long notes a little.
                    glide = glide + 0.16 * np.sin(2 * np.pi * 5.4 * time) * np.clip((time - 0.25) / 0.3, 0, 1)
                places = np.cumsum(2 ** (glide / 12)) - 1 - order * 0.0015 * RATE
                sound += np.interp(places, np.arange(source.shape[1]), source[0], left=0.0, right=0.0)
            if mute:
                sound = low_pass(sound, 1500) * np.exp(-time * mute)
            sound *= loud * fades(count, 0.0008, 0.010)
            first = int((at * self.loop.step_s + late + self.loop.rng.normal(0, 0.0018)) * RATE)
            np.add.at(out, (first + np.arange(count)) % self.loop.total, sound)
        return out / np.sqrt(np.mean(out**2))


def amplifier(track, gain, bright=4700.0, low=95.0):
    """A tight, loud valve amplifier into a closed cabinet. Runs around the end of the loop."""
    lead = RATE
    track = np.concatenate([track[-lead:], track, track[:lead]])
    track = high_pass(track, 110.0)
    track = track + 0.9 * band(track, 600, 1400, 1)
    wide = resample_poly(track, 4, 1)
    wide = np.tanh(wide * gain + 0.12) - np.tanh(0.12)
    wide = np.tanh(high_pass(wide, 30.0 / 4) * 1.6)
    track = resample_poly(wide, 1, 4)
    track = high_pass(low_pass(track, bright, 4), low, 2)
    track = track - 0.45 * band(track, 330, 620, 1) + 0.55 * band(track, 2100, 3600, 1)
    return track[lead: -lead]


class Piano:
    """Every third note was recorded at 16 strengths. Three of them are used."""

    NAMES = ("A", "C", "D#", "F#")

    def __init__(self, loop):
        self.loop = loop
        self.have = {number(f"{name}{octave}"): f"{name}{octave}" for octave in range(1, 8) for name in self.NAMES}

    def play(self, track, bar, step, length, note, loud=0.7, pan=0.0):
        near = min(self.have, key=lambda have: abs(have - note))
        layer = 6 if loud < 0.45 else 10 if loud < 0.8 else 14
        source = recording("piano", f"Samples/{self.have[near]}v{layer}.flac", 2)
        sound = pitched(source, note - near, length * self.loop.step_s + 0.28)
        sound = sound / np.abs(source).max() * loud * fades(sound.shape[1], 0.0005, 0.27)
        late = self.loop.rng.normal(0, 0.003)
        for side in range(2):
            self.loop.put(track, sound[side], bar, step, 1.0, (-0.75 if side == 0 else 0.75) + pan * 0.25, late)


class Kit:
    """A rock kit with a microphone at every drum, two above it and two in the room."""

    CLOSE = {"KdrumL": "KdrumL", "KdrumR": "KdrumR", "Snare": "Snare_top", "Tom1": "Tom1", "Tom2": "Tom2",
             "Tom3": "Tom3", "Tom4": "Tom4", "HihatClosed": "Hihat", "HihatOpen": "Hihat",
             "RideL": "RideL", "RideR": "RideR", "RideLBell": "RideL"}

    def __init__(self, loop, room=0.35):
        self.loop, self.room = loop, room
        self.turns = {}

    def hit(self, track, piece, bar, step, loud=1.0, takes=(5, 6, 7), length=1.6, pitch=0.0, pan=0.0):
        turn = self.turns[piece] = self.turns.get(piece, -1) + 1
        take = takes[turn % len(takes)]
        late = self.loop.rng.normal(0, 0.0015)
        mics = [("OHL", -0.9, 0.7), ("OHR", 0.9, 0.7), ("AmbL", -0.9, self.room), ("AmbR", 0.9, self.room)]
        if piece in self.CLOSE:
            mics.append((self.CLOSE[piece], pan, 1.0))
        if piece == "Snare":
            mics.append(("Snare_bottom", pan, 0.45))
        for mic, side, gain in mics:
            source = recording("kit", f"DrumGizmo/MuldjordKit/Samples/{piece}/{take}-{piece}-{mic}.flac")
            sound = pitched(source, pitch, min(length, source.shape[1] / RATE))[0]
            self.loop.put(f"{track}", sound * gain * fades(len(sound), 0.0003, 0.08), bar, step, loud, side, late)


def press(track, amount=2.0):
    """Push the peaks down, so quiet parts come forward."""
    peak = np.sqrt(np.mean(track**2)) * 4
    return np.tanh(track / peak * amount) * peak / amount


def around(change, track):
    """Filters start from silence. Give them the end of the loop first, so the seam stays clean."""
    return change(np.concatenate([track[-RATE:], track]))[RATE:]


def shelf(track, tone, gain, kind="low"):
    """Lift or lower everything below the tone, or above it with `high`."""
    filters = butter(1, tone, kind, fs=RATE, output="sos")
    return track + around(lambda piece: sosfilt(filters, piece), track) * (gain - 1)


def follow(loop, kicks, depth, release=0.16):
    """Everything else steps back for a moment at every kick."""
    gain = np.zeros(loop.total)
    for at in kicks:
        gain[int(at * loop.step_s * RATE) % loop.total] = 1.0
    decay = np.exp(-1.0 / (release * RATE))
    twice = lfilter([1.0], [1.0, -decay], np.concatenate([gain, gain]))[loop.total:]
    return 1.0 - depth * np.minimum(twice, 1.0)
