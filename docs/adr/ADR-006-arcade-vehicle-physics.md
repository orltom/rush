# ADR-006 — Custom arcade vehicle physics at a fixed tick rate

Status: Accepted

## Context

We need predictable arcade handling, cars that feel different and tests that produce
repeatable results. A general rigid-body model would be harder to tune and test.

## Alternatives

`VehicleBody3D` and a full simulation were harder to tune and to test.

## Decision

Update each car at a fixed rate in track coordinates. Each profile sets the car's
handling. The keyboard, AI and replay send the same type of driving command. Light
contacts push cars apart or let them scrape along the rails. Hard impacts trigger the
shared one-second reset. The race director keeps time and controls the result during a
reset. Suspension, body roll, wheel movement and camera effects follow the
simulation.

## Consequences

Test changes to handling or balance with repeatable driving and contact tests, then try
them on the short course and later on the production tracks. The controller and vehicle definitions hold the tuning
values.
