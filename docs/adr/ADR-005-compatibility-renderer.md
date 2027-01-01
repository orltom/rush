# ADR-005 — Compatibility renderer

## Decision

Use Godot's Compatibility renderer for development and native packages. Offer three presets for anti-aliasing. Above 1080p, AUTO may draw the 3D view with fewer pixels when the graphics card is at its limit. The player can switch it off. Measure on the target device with `task run LOG=true` before adding costly effects.

## Why

Compatibility provides one rendering path to tune and test. Supporting separate renderer paths would increase the work needed to tune and review the same scenes.
