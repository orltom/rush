# ADR-003 — Blender assets exported as GLB

## Decision

Author reusable cars and scenery in Blender and export models as GLB for Godot. Keep the source or generator and the import settings needed to repeat the export. Work in metres and name materials consistently. Bake fine detail where extra geometry would add cost during a race. Record the Blender version and the checksums of the exports in each tool folder.

## Why

A repeatable export lets us revise the art while keeping the game and its builds usable without Blender. Setup, checks and CI use the committed files.
