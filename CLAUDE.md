# CLAUDE.md

Guidance for Claude Code when working in this repository.

## What it is

TinyMPC: an ADMM solver for linear MPC on microcontrollers. This checkout is the C++ core (0.2.0, 023f36b).
Papers: TinyMPC (ICRA 2024, arXiv 2310.16985), adaptive rho (IROS 2025), Conic-TinyMPC (ICRA 2026).
The Docker files here are the replication of the **ICRA 2024** paper. Its experiments are not in this repository:

- `RoboticExplorationLab/mcu-solver-benchmarks`, folder `ICRA_benchmarks`: Teensy programs and problem data of Fig. 3.
- `RoboticExplorationLab/tinympc-crazyflie-firmware`: branches `khai/tracking` (figure eight) and `demos/avoid-stick`.
- Branch `demos/avoid-stick-plane-constraint` of this repository: solver with obstacle and plane constraints.

## Build and run

```bash
mkdir build && cd build && cmake .. && cmake --build .
./examples/quadrotor_hovering        # also cartpole_example, quadrotor_tracking, rocket_landing_mpc, ...
```

No build type is set, so the default build is unoptimised. There are no tests in this commit.

## Architecture

- `src/tinympc/tiny_api.cpp`: setup, Riccati cache (`tiny_precompute_and_set_cache`), constraint setters.
- `src/tinympc/admm.cpp`: `solve()` = linear cost, backward pass, forward pass, projections, duals, termination.
- `src/tinympc/codegen.cpp`: writes `tiny_data.cpp/.hpp` and `tiny_main.cpp`.
- `src/tinympc/types.hpp`: dynamic Eigen matrices of `double`. The programs of the ICRA 2024 paper used fixed-size `float`.
- `include/Eigen`: bundled Eigen.

## Docker (replication)

```bash
docker build -t tinympc-icra24:demo .
docker run --rm --cpus=2 tinympc-icra24:demo                           # all parts, then the verdict
docker run --rm --cpus=2 tinympc-icra24:demo docker/run_demo.sh speed  # one part
```

Parts: `quality` (both solvers against Clarabel), `memory` (Teensy builds with PlatformIO), `speed` (instructions on an
emulated Cortex-M7), `flightlogs` (the authors' Crazyflie logs), `figure8` (the authors' controller in our own simulation;
a stand-in for the flight). `obstacle` is not in `all`: that stand-in is inconclusive. `docker/verdict.py` holds the values of Fig. 3 and the pass criterion.
Everything in `docker/` was written for the replication and is not the authors' code.
