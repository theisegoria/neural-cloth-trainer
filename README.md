# Neural Cloth Trainer

Neural Cloth Trainer is a standalone macOS workbench for training PBNS-style
neural cloth weights for cloth-simulated garments. It is built as a native
macOS 26 SwiftUI app with Liquid Glass surfaces, an always-visible garment
catalog, training workbench, and inspector/preview pane.

The app is import-first: it does not ship built-in garment presets. Use the
Import Garments action to add `.garment` files to a local catalog. Files whose
metadata marks them as not cloth-simulated remain visible as ineligible
references so asset teams can see why they were skipped.

## Build

```sh
swift test
./script/build_and_run.sh --build-only
./script/build_and_run.sh
```

The build script compiles the local SwiftPM package product
`ClothTrainerStandalone`, stages `Neural Cloth Trainer.app`, signs and verifies
a scratch copy under `/private/tmp`, then copies the app into `dist/`.

## Worker Contract

The app expects an optional local Python worker at `tools/cloth_train`:

```sh
python3 -m cloth_train.cli --emit-events --garment <path> --out <dir> ...
```

Worker progress is newline-delimited JSON with schema `cloth_train.event.v1`.
See `PROTOCOL.md` for the complete event list. The UI treats missing worker
state honestly: catalog import and inspection remain available, while training
commands stay disabled until the worker is installed or configured.

## Repository Layout

```text
Package.swift
ClothTrainerStandalone.xcodeproj/
Resources/AppIcons/
Sources/ClothTrainerKit/
Standalone/Sources/ClothTrainerStandalone/
StandaloneSupport/
Tests/ClothTrainerKitTests/
script/build_and_run.sh
PROTOCOL.md
CHECKLIST.md
```

`StandaloneSupport/` contains the small neutral Swift support shims needed by
the public standalone release. They replace the larger internal tool-suite
dependencies with only the window chrome, native controls, logging, and command
helpers used by this app.
