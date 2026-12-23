# CLAUDE.md

Guidance for Claude Code when working in this repository.

## What it is

TinyMPC: an ADMM solver for linear MPC on microcontrollers. This checkout is the C++ core (0.2.0, main at 7adecb8; the replication was first made with 023f36b).
Papers: TinyMPC (ICRA 2024), adaptive rho (IROS 2025), Conic-TinyMPC (ICRA 2026: second-order cones and code generation).
Wrappers are in other repositories (tinympc-python, -julia, -matlab). The boards' benchmark programs and raw measurements
are in RoboticExplorationLab/mcu-solver-benchmarks.

## Build and run

```bash
mkdir build && cd build && cmake .. && cmake --build .
./examples/quadrotor_hovering        # also cartpole_example, quadrotor_tracking, rocket_landing_mpc, ...
./examples/codegen_cartpole          # writes tinympc_generated_code_cartpole_example/
```

No build type is set, so the default build is unoptimised. There are no tests in this commit.

## Architecture

- `src/tinympc/tiny_api.cpp`: setup, Riccati cache (`tiny_precompute_and_set_cache`), constraint setters.
- `src/tinympc/admm.cpp`: `solve()` = linear cost, backward pass, forward pass, projections (`project_soc`), duals, termination.
- `src/tinympc/codegen.cpp`: writes `tiny_data.cpp/.hpp` and `tiny_main.cpp`.
- `src/tinympc/types.hpp`: dynamic Eigen matrices of `double`, so the solver uses the heap.
- `include/Eigen`: bundled Eigen.

Known problems in this commit (details in the replication log):

- `project_soc` is a Euclidean projection only for mu = 1 (open PR 90 keeps the formula);
  `docker/patches/euclidean_soc_projection.patch` corrects it.
- `tiny_set_cone_constraints` takes the state cones first; `rocket_landing_mpc.cpp` passes the input cones first
  and never sets `en_state_soc` / `en_input_soc`, so that example runs without cones.

## Docker (replication)

```bash
docker build -t osrr/tinympc__tinympc:demo .
docker run --rm --cpus=2 osrr/tinympc__tinympc:demo                          # all parts, then the verdict
docker run --rm --cpus=2 osrr/tinympc__tinympc:demo docker/run_demo.sh qemu  # one part
```

Parts: `examples`, `rawdata` (authors' board data), `memory` (Teensy 4.1 build with PlatformIO), `qemu` (the authors' Teensy
programs on an emulated Cortex-M7), `quality` (against Clarabel), `table2` (Table II),
`posthoc` (not in the verdict: which problem the authors' program solves). `docker/bench` and `docker/mcu`
hold the scripts; they are written for the replication and are not the authors' code.
- `tiny_set_cone_constraints`: input cones first in `tiny_api.hpp`, state cones first in `tiny_api.cpp`; the arguments are exchanged.
