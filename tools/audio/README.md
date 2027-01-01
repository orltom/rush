# Sound and music

Engines, tyres, wind, nitro and crashes come from openly licensed files by other authors.
The race signals, the music of Pacific Highway and the wind of the snowstorm are
synthesised here. The pieces for the other tracks are played with recorded instruments
from open libraries.
[Sound credits](../../docs/SOUND_CREDITS.md) names every author and licence. The game,
`task setup`, `task check` and CI never run these scripts. They use the committed files.

## Regenerate

Use Python 3 with NumPy and SciPy, and FFmpeg with libvorbis. The files were rendered with
NumPy 2.5.3 and SciPy 1.18.1. Run from the repository root:

```sh
python3 tools/audio/prepare_samples.py /tmp/rush-sources game
python3 tools/audio/make_signals.py game
python3 tools/audio/make_music.py dusk game/tracks/pacific_coast/pacific_dusk.ogg
python3 tools/audio/make_alpine.py game/tracks/alpine_pass/alpine_morning.ogg
python3 tools/audio/make_wind.py game/tracks/scenery/storm_wind.ogg
python3 tools/audio/make_canyon.py game/tracks/red_canyon/canyon_heat.ogg
```

The first script downloads its sources from the fixed GitHub commits in `sources.json` and
checks them. `instruments.json` does the same for the instruments of the music. They are
fetched when a piece is rendered.

Accept only CC0 and CC BY sources with a named author. GPL, NC and ShareAlike files do not
fit this project. Add each new file to `sources.json` and to the credits.

## Where files belong

| Kind | Format | Place |
| --- | --- | --- |
| Voice of a car: engine, exhaust, bangs, gears | WAV, mono, 16 bit | `game/vehicles/sounds/<car>/` |
| Tyres, brakes, nitro, wind | WAV, mono, 16 bit | `game/vehicles/sounds/driving/` |
| Contacts and crashes, numbered takes | WAV, mono, 16 bit | `game/vehicles/sounds/impacts/` |
| Countdown, GO, finish | WAV, mono, 16 bit | `game/audio/` |
| Music of a landscape | Ogg Vorbis, stereo | next to the track |

This follows the Godot guides for [audio import][import] and [project organisation][org]:
WAV for short effects because it is cheap to play, Ogg Vorbis for music because it is
small, mono for effects, files next to their owner, names in snake_case and reverb on a
bus instead of in the file.

- Commit the `.import` file with each sound. It holds the loop setting. Loops need
  `edit/loop_mode=2` for WAV and `loop=true` for Ogg Vorbis.
- WAV files are packed as Quite OK Audio, the Godot default.
- Engine loops off the throttle and exhausts are stored at 22.05 kHz. They are dark.

## Add a car or a landscape

- Car: create a `VehicleSound` with its loops and gears and set it as `sound` in the
  `VehicleDefinition`. Without one the car borrows the balanced voice.
- Landscape: set `music` in the `TrackDefinition` to a looping piece. It runs on from the
  menu through the race without a restart.

## Mix

`Impacts` feeds `Effects`, `Music` and `Effects` feed `Master`. Impacts push the music
down for a moment. A limiter holds the output at -1 dB. Aim for about -20 LUFS over a race.

[import]: https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/importing_audio_samples.html
[org]: https://docs.godotengine.org/en/4.5/tutorials/best_practices/project_organization.html
