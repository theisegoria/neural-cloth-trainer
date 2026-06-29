# Cloth Trainer Worker Protocol

Schema: `cloth_train.event.v1`

`ClothTrainerKit` launches the local Python worker as:

```sh
python3 -m cloth_train.cli --emit-events --garment <path> --out <dir> ...
```

With `--emit-events`, stdout is a stream of newline-delimited JSON objects.
The GUI ignores non-JSON text and JSON objects whose `schema` does not match
`cloth_train.event.v1`.

Required event kinds:

- `run_start`: garment metadata, planned `samples`, `epochs`, backend, seed.
- `phase_start`: `phase`, plus `total` for `sample_generation` or
  `total_epochs` for `training`.
- `sample_progress`: `current`, `total`, optional `wall_ms_per_sample`.
- `epoch_done`: `epoch`, `loss_total`; `loss_recon`, `loss_strain`,
  `loss_bend`, and `loss_collision` are optional so the NumPy reference path
  can stream its dominant L1 reconstruction term while the torch path can
  report the full PBNS objective.
- `intermediate_export`: `epoch`, `obj_path`.
- `phase_done`: `phase`, optional `wall_ms`, and for `coreml_export`,
  `mlpackage_path`, `cloth_weights_path`, `weights_hash`.
- `run_done`: `exit_code`, optional `summary`.

The tool does not infer success from prose logs. A subprocess exit code still
owns final run state; events only update UI progress and artifact hints.
