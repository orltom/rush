# ADR-002 — Go Task and direnv

## Decision

Use Go Task as the entry point for setup, play, checks and builds. Pin the tools and export templates used by those tasks. Use direnv for the local tool path. Developers and CI run the same tasks.

## Why

Shared commands and pinned versions make it easier to reproduce a build or failure on Linux and macOS.
