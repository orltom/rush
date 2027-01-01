# Requirements

This is the target for the Pacific Rush port. Each issue defines what must work at that stage.

## Player features

| ID | Requirement |
| --- | --- |
| F-01 | Players see their car from an elevated 3D chase camera with a clear view of the road ahead. |
| F-02 | Players race through fictional landscapes: a coast, a mountain pass and a desert canyon. |
| F-03 | Players see a cinematic, natural-looking landscape. The light can change slowly during a race while road and cars stay readable. |
| F-04 | Players can choose one of the three [tracks](#tracks) and race from start to finish. A race takes 5–8 minutes. |
| F-05 | Players race five AI opponents with the same vehicle limits and see the result as soon as they finish. |
| F-06 | Players choose among three visually distinct sports cars with different handling, a matching image and comparable stats. |
| F-07 | Players start each race from the last grid position. |
| F-08 | Players get arcade handling and a limited nitro supply. It recharges over time and faster while drifting. |
| F-09 | Players can push and be pushed by other cars. After a heavy crash, the car resets after one second and has no persistent damage. |
| F-10 | Players encounter occasional civilian traffic travelling in the race direction. |
| F-11 | Players race in single-player mode at one difficulty. |
| F-12 | Players can navigate and race with the keyboard. The interface is in English. |
| F-13 | Each track has its own original music. Players hear cues for the engine, tyres, nitro, collisions, start and finish. They can adjust the volume or mute the game. |

## Tracks

The lengths describe the current game. A comparable version needs three complete tracks
with these features and may use other lengths.

| ID | Track | What sets it apart |
| --- | --- | --- |
| F-14 | Pacific Highway, 22.2 km | Harbour, old town, fishing village, bridge and tunnels by the sea. The sunset turns into night. Calm electronic music. |
| F-15 | Alpine Pass, 23.7 km | Hairpins, a mountain village and waterfalls. Snow storm with gusts and icy road around the summit. Piano with a fast electronic beat. |
| F-16 | Red Canyon, 27.9 km | Deep gorge with tunnels, a desert town, falling rocks and a gap to jump over. The morning gets brighter. Heavy metal with a western melody. |

## Quality and compatibility

| ID | Requirement |
| --- | --- |
| Q-01 | Players can choose Low, Medium or High and use fullscreen or windowed mode. Internal rendering has a floor of 1920 × 1080 or the corresponding higher resolution for other aspect ratios. The optional AUTO mode can scale the 3D view on higher-resolution screens and keeps at least 1080 lines. |
| Q-02 | The game saves settings and the ten best times of each track with names locally. It runs offline without an account. A failed write or a damaged file leaves it playable with safe defaults. |
| Q-03 | Players can unpack and launch a portable native build on macOS (ARM64 or Universal) and Linux (x86_64) without installing a separate runtime. |
| Q-04 | Peak memory stays at or below 8 GB on the reference devices. The range of 2–4 GB is a provisional target. |
| Q-05 | Provisional: at Medium, the median is at least 60 FPS and the 1% low at least 45 FPS on the reference devices. |

The owner confirms the provisional targets after measurement. Record new measurements in the relevant issue.

## Release and development

| ID | Requirement |
| --- | --- |
| RD-01 | The owner decides when a repository or a package becomes public. |
| RD-02 | Verify usage and redistribution rights for all included assets, including the three car designs and selection images. Get approval before incurring CI costs. |
| RD-03 | Record decisions that are hard to reverse before implementing them. Track open work in GitHub Issues. Build and test the native packages before a release. |
| RD-04 | Add validated tracks, cars and input adapters through stable interfaces and shared game logic. Keep test fixtures out of release builds. |
| RD-05 | CI stays within the free quota. Each system gets one portable archive, signed and notarized only if that is free. |
