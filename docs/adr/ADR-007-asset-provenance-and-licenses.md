# ADR-007 — Asset provenance and licensing

## Decision

Use original assets or third-party assets under an open license that allows anyone to use, change and share them, in both the repository and the packaged game. This applies to sounds, images, models, textures and fonts.

- Prefer CC0 or CC BY. Exclude material with noncommercial or no-derivatives terms, or with unclear rights.
- Check the terms of the specific file at its source. A free download alone gives no permission to share it.
- Record the source, author, license and version, required credit and changes when an asset is added. Add a revision or checksum where available.
- Keep the applicable notices with the distributed material.

## Why

An asset can be free to use while its source files still have redistribution limits. Checking early avoids reworking the art or audio at release time. The [project licenses](../../LICENSE.md) let others reuse the game, including commercially, so noncommercial material would not fit.
