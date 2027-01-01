# ADR-010 — Long tracks from sections

## Decision

Describe a long track as a list of `TrackSection` resources. A section has a length, a
turn, a climb and a place such as a harbour, village or bridge. It can also carry snow and ice, a gap, falling
rocks or a waterfall. Bends and climbs start and
end at zero, so any two sections fit together. `TrackQuery` turns them into road position,
curvature, grade and lanes.

Build the road, land, plants and towns from the same sections when the race loads. Draw the
road in pieces, and distant buildings in a plain shape. Keep the landscape as its own scene,
so only the track that is raced gets loaded. Inland tracks share one scene script and differ in
their style resource.

## Why

Modelling 22 km by hand would take much longer and would split the road, its collision and
the data for the rivals. With sections, a check can drive the whole road and prove that no
ground or building stands on it. A new track needs data and a landscape, and uses the same
race.
