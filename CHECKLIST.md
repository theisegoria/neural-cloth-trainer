# ClothTrainerKit — Tier A Checklist

- [x] Launches with shared macOS 26 Liquid Glass chrome.
- [x] Ships a standalone Neural Cloth Trainer wrapper and focused Xcode project.
- [ ] Registers in the launcher command palette with product scope and tier.
- [ ] Scans `assets/garments` and separates cloth-simulated garments from ordinary outfit pieces.
- [ ] Surfaces missing `tools/cloth_train` worker state honestly.
- [ ] Builds a deterministic `python -m cloth_train.cli --emit-events` command line.
- [ ] Parses only `cloth_train.event.v1` JSON-line progress events.
- [ ] Shows XPBD sample-generation progress.
- [ ] Shows per-epoch loss history.
- [ ] Provides cancel semantics for the worker process.
- [ ] Browses cooked `.cloth_weights` and `.mlpackage` outputs.
- [ ] Provides a side-by-side cloth preview surface.
- [ ] Exposes shortcut/App Intent plans for train, compare, export, reveal, and full-catalog bake.
- [x] Includes focused unit tests for catalog scanning, event parsing, and store state.
- [x] Documents the local worker protocol for standalone releases.
