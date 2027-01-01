# ADR-004 — Shared interfaces for cars, tracks and input

## Decision

Describe cars and tracks with validated resources and stable IDs. A catalog lists the cars on offer and refuses invalid or duplicate entries. Let race logic, vehicle physics, AI and scenery query the same road and lane data. Map keyboard, replay and AI input to the same driving commands.

## Why

The short course and production tracks can share the same race logic. New cars or input sources can use the existing simulation. A car's body, paint and plate never change how it drives.
