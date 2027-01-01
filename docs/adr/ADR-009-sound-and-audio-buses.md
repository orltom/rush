# ADR-009 — Sound follows the race state

## Decision

Use edited CC0 and CC BY recordings for the car and for impacts. Use original music and
race signals. `RaceAudio` reads the race and plays the sounds. It never changes how a car drives.

- `VehicleSound` holds a car's engine loops, exhaust and shifts as data. `Gearbox` works
  out an audible gear and engine speed from the road speed. Each car has its own voice.
  Rivals are heard from where they drive, with one loop each.
- `ImpactSounds` picks a sound from what was hit, from which side and how hard.
  The car's mass and the closing speed set the level and pitch.
- Wind becomes more prominent at high speed.
- `TrackDefinition` names the music. It loops from the menu into the race without a restart.
- Music and effects have separate buses and volumes. Impacts lower the music briefly, and
  the tunnel adds an echo to the effects.

## Why

Recorded engines and crashes sound more natural than synthesised ones. Keeping the sounds
outside the driving model lets the checks compare levels and events without listening, and
a car or track can bring its own sound as data.
