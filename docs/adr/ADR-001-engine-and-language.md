# ADR-001 — Godot and typed GDScript

## Decision

Use Godot 4.5.1 with typed GDScript and matching export templates. Bundle the runtime in each native package so players can launch it without installing Godot.

## Why

Godot covers 3D gameplay and desktop export in one tool. Starting with Unreal would add build complexity. Starting with a browser engine would add work on driving physics and desktop packaging.
