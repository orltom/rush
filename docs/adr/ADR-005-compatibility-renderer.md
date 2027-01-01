# ADR-005 — Compatibility renderer

## Decision

Use Godot's Compatibility renderer for development and native packages. Start with simple lighting and measure the short course on the target hardware before adding costly effects.

## Why

This carries over the rendering path used in the source game. Supporting separate renderer paths would increase the work needed to tune and review the same scenes.
