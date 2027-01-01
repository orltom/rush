# ADR-004 — Shared interfaces for cars, tracks and input

## Decision

Describe cars and tracks with validated resources and stable IDs. Let race logic, vehicle physics, AI and scenery query the same road and lane data. Map keyboard, replay and AI input to the same driving commands.

## Why

The short course and production tracks can share the same race logic. New cars or input sources can use the existing simulation.
