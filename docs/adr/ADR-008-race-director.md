# ADR-008 — Separate race rules from vehicle control

## Decision

Let the race director own grid order, countdown, time and finish results. Give
each entrant the same vehicle controller. The screen reads the race state to
show the countdown and result, and starts a fresh race when the player retries.

Rivals take turns through the cars on offer, starting with the one after the
player's. Every car keeps its own limits, whoever drives it. Use a seed to choose rival driving styles and civilian traffic. A rival that falls far behind takes more risks within the limits of its car. Rivals and
civilians use the same driving commands and contact rules as the player. Only
race entrants occupy grid slots and receive a rank.

## Why

The race rules can be checked independently of the camera and menus. Adding
opponents changes who enters the race and how they drive, without changing how
the player's car or result is handled.
