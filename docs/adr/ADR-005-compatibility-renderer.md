# ADR-005 — Compatibility renderer

## Decision

Use Godot's Compatibility renderer for development and native packages. Start with simple lighting and measure the short course on the target hardware before adding costly effects.

## Why

Compatibility provides one rendering path to tune and test. Supporting separate renderer paths would increase the work needed to tune and review the same scenes.
