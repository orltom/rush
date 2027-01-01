# ADR-008 — Separate race rules from vehicle control

## Decision

Let the race director own grid order, countdown, time and finish results. Give
each entrant the same vehicle controller. The screen reads the race state to
show the countdown and result, and starts a fresh race when the player retries.

## Why

The race rules can be checked independently of the camera and menus. Adding
opponents changes who enters the race and how they drive, without changing how
the player's car or result is handled.
