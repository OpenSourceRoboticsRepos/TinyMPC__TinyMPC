---
venue: ICRA
year: 2024
repo: TinyMPC__TinyMPC
url: https://github.com/TinyMPC/TinyMPC
commit: 023f36b
paper: "TinyMPC: Model-Predictive Control on Resource-Constrained Microcontrollers"
languages: C++ (Eigen), C
ros: none
upstream_docker: none
replication_files: "CLAUDE.md, Dockerfile, .dockerignore, docker/run_demo.sh, docker/problems.sh, docker/verdict.py, docker/bench/*, docker/mcu/*, docker/crazyflie/*"
base_image: python:3.11-slim-bookworm
gpu_required: "no"
data: "downloaded: the authors' benchmark programs and problem data (mcu-solver-benchmarks dfa77a5), Crazyflie firmware with flight logs (tinympc-crazyflie-firmware 4fbfd17)"
demo: "authors' TinyMPC and OSQP programs of Fig. 3: first control against Clarabel, Teensy builds for memory, instructions on an emulated Cortex-M7; authors' Crazyflie flight logs; authors' figure-eight controller in our own simulation"
run_command: "docker build -t tinympc-icra24:demo . && docker run --rm tinympc-icra24:demo"
result: partial
result_detail: "No boards here, no times measured. Authors' Fig. 3 programs: TinyMPC needs 3.9 to 7.5x fewer instructions per iteration than OSQP on an emulated Cortex-M7 (12 of 12 cases; paper up to 8.85x in time); memory of 36 of 36 bars within 6 %, OSQP n=16 does not fit the Teensy; TinyMPC's first control within 0.09 % of Clarabel. Not met: no convergence in 4000 iterations in 36 of 190 steps at n=32 (OSQP 16 steps in six problems); OSQP n=16 is 498 kB, not above 512, by PlatformIO's formula. Flights not testable. [demo] RESULT: FAIL (7 of 9 checks)"
fixes: "two size macros added to 20 of 24 OSQP problem headers, which are older than the authors' main.cpp; PlatformIO platform version pinned; start-up code, Arduino substitute, Clarabel comparison and quadrotor model written by us; no upstream file changed"
image_size: 1.8 GB
build_minutes: 5
work_minutes: 55
date: "2026-12-23"
---

## Summary

Partial. The paper presents TinyMPC, an MPC solver for microcontrollers, and compares it with OSQP on a Teensy 4.1 and with
four controllers on a Crazyflie. We have neither, so **no time was measured and nothing was flown here**.

Confirmed, within those limits:

- **Fewer instructions per iteration.** On an emulated Cortex-M7 the authors' TinyMPC program needs 3.9 to 7.5 times fewer
  instructions per iteration than their OSQP program, in all 12 cases where Fig. 3 shows both. The paper reports
  up to 8.85x in time. These are instructions, not time.
- **Memory.** The static variables of our builds explain Fig. 3 exactly for all 21 TinyMPC bars, up to one constant of 315.4 kB for the code.
  OSQP does not fit in the Teensy's RAM at n=16, and TinyMPC fits at n=32, as the paper says.
- **Correct solutions.** TinyMPC's first control agrees with an exact solver within 0.03 % of the input limit in 21 of 22
  problems, and within 0.09 % at n=32.

Not confirmed or different:

- **Convergence.** At n=32 TinyMPC reaches the limit of 4000 iterations in 36 of 190 steps. OSQP does so in 16 steps over six
  problems. The control is still accurate. This fails our criterion C3.
- **Memory limit by PlatformIO's formula.** Our criterion used PlatformIO's RAM number, which gives 498 kB for OSQP at n=16 and so
  is not above 512 kB. This fails C2 as we wrote it, although the Teensy tool reports that the program does not fit.
- **Flights.** Not testable. The authors' figure-eight controller works in our own simulation, which is only a stand-in.

The demo therefore ends with `RESULT: FAIL`. That is the expected output.

## Repository

The paper's experiments are not in this repository, which now holds a later, general library (0.2.0).

| Used for | Repository and commit | Why this one |
|---|---|---|
| Base of this replication | TinyMPC 023f36b (2026-09-02) | the checkout to replicate; there are no tags |
| Fig. 3 | RoboticExplorationLab/mcu-solver-benchmarks dfa77a5, folder `ICRA_benchmarks` | the authors' Teensy programs and problem data for this paper |
| Figure eight, flight logs | RoboticExplorationLab/tinympc-crazyflie-firmware 4fbfd17, branch `khai/tracking` (2023-09-15) | last state of that branch; 500 Hz and N=15 as in the paper |
| Obstacle avoidance | firmware b68e365, branch `demos/avoid-stick` (2023-09-10), and TinyMPC 169f9b9, branch `demos/avoid-stick-plane-constraint` (2023-09-09) | the only versions with the moving sphere and the plane x=0 |

- The **library at 023f36b is not what was tested**: it uses `double` and dynamic matrices, the paper's programs use `float` and fixed sizes.
- The authors' raw timing or memory data for Fig. 3 are not released. The spreadsheets in that repository belong to the later paper.
- The later paper (Conic-TinyMPC, ICRA 2026) was replicated from the same commit; see `ICRA/2026/TinyMPC__TinyMPC.md`.
- The authors' PlatformIO projects name the board `teensy40`, the paper a Teensy 4.1. Both have the same processor and 512 kB of RAM.

### Claims of the paper

Text, tables and figures were read from arXiv 2310.16985v4, as text and as page images. The values of Fig. 3 come from its vector drawing.

| Claim | Paper | Hardware needed | Here |
|---|---|---|---|
| Largest speed-up per iteration over OSQP | 8.85x | Teensy | 7.5x fewer instructions (emulated) |
| OSQP exceeds 512 kB at n=16 | yes | no | yes by the Teensy tool (9696 bytes too many); 498 kB by PlatformIO's formula |
| TinyMPC memory at n=32 | "around 400 kB" (453 kB in Fig. 3) | no | 455 kB (variables + code, 1000 bytes) |
| Figure eight, 500 Hz, N=15: at most 7 iterations | yes | Crazyflie | at most 4 in our simulation; the firmware's own limit is 6 |
| Figure eight: solved in under 2 ms | yes | Crazyflie | authors' earlier flight logs: at most 1.08 ms |
| Only TinyMPC tracks the fast figure eight (1.5 m/s, 20 degrees) | yes | Crazyflie | not testable |
| Recovery from 90 degrees: 23 cm (PID 40, Brescianini 65, INDI and Mellinger crash) | yes | Crazyflie | not testable |
| Moving obstacle, 100 Hz, N=20, about 5 cm from the plane x=0 | yes | Crazyflie | not testable; our stand-in is inconclusive |

## Steps

1. **Pass criterion.** Written before the first build. The paper, the source code and the range of the flight-log latencies had been seen.
   It was not changed afterwards.
   - C1: (a) TinyMPC needs fewer instructions per iteration than OSQP in all 12 points with both solvers; (b) largest ratio at least 4.4;
     (c) correlation with the times of Fig. 3 at least 0.95 for each solver.
   - C2: PlatformIO's RAM number in units of 1024 bytes, (a) within 10 % of every bar inside the drawn range of Fig. 3; (b) above 512 kB for
     OSQP at n=16 and below for TinyMPC at n=32.
   - C3: both solvers converge in every step within 4000 iterations, and TinyMPC's first control is within 1 % (median) and 5 % (largest)
     of the input limit from Clarabel.
   - C4: (a) latency below 2 ms in all samples of the authors' flight logs with N=15; (b) figure-eight controller in our simulation: converged
     in every step with at most 7 iterations, no crash.
   - Whatever the outcome, the result stays at most `partial`. The text of the criterion says 22 TinyMPC memory bars; Fig. 3 has 21.
2. **OSQP programs do not compile as committed.** 20 of the 24 problem headers are older than the authors' `main.cpp`:
   `error: 'SIZE_Q' was not declared in this scope`. We append the two macros with the formulas of the authors' `gen_mpc_problem.py`.
3. **Emulation.** `qemu_count.sh` links the authors' programs with our start-up code and runs them on QEMU's mps2-an500 (Cortex-M7), where the
   timer returns the number of executed instructions.
4. **Memory.** All 44 programs were built with PlatformIO (teensy 4.18.0). In the first run our script found no RAM number, because PlatformIO
   switches its own RAM line off for Teensy 4. We now apply PlatformIO's formula (`SIZEDATAREGEXP` in its `builder/main.py`:
   `.text.itcm` + `.data` + `.bss`) to the same builds. With this reading C2b fails. With the output of `teensy_size` it would pass.
5. **Solution quality.** `quality.py` runs both of the authors' solvers on the PC along their closed loop and solves each step also with Clarabel.
   Each solver is compared with the exact solution of its own problem, because the two problems differ (see Limitations).
6. **Flight logs.** Decoded with the authors' `cfusdlog.py`.
7. **Figure eight.** `controller_tinympc.cpp` is included unchanged. The quadrotor model is ours: rigid body, gains from the authors' own B matrix,
   no drag, perfect state, motor delay 0, 20 or 40 ms. The same program also runs on an emulated Cortex-M4F.
8. **Obstacle.** One attempt with the authors' solver, parameters and constraint construction, driving their linear model directly. The drone
   did not avoid the sphere in any of eight variants. We do **not** count this against the paper: the sphere's path and speed are ours (the
   program that sent them is not released), and on the drone the MPC only gave set points to the firmware's PID, which we left out. It is
   available as `docker/run_demo.sh obstacle` and is not part of the demo.

Containers had 2 CPUs and no GPU, on a shared computer.

## Result

The full demo was run twice on the final image, with identical output:

```
[demo] C1a TinyMPC cheaper per iteration: pass - 12 of 12 points
[demo] C1b largest ratio at least 4.4: pass - 7.54 at Nh_4 (paper: 8.85 in time)
[demo] C1c correlation with the times of Fig. 3: pass - TinyMPC 0.9990, OSQP 0.9857
[demo] C2a memory within 10 % of Fig. 3: pass - 36 of 36 bars, worst -5.77 % at ('tinympc', 'nx_4')
[demo] C2b 512 kB limit: FAIL - OSQP n=16: 497.9 kB, TinyMPC n=32: 430.0 kB (teensy_size: -9696 and 58720 bytes left)
[demo] C3a both solvers converge in every step: FAIL - 44 runs; steps without convergence in 4000 iterations: osqp nx_8 1, osqp nx_28 2, tinympc nx_32 36, osqp nx_32 7, osqp Nh_30 3, osqp Nh_40 2, osqp Nh_50 1
[demo] C3b first control of TinyMPC against Clarabel: pass - largest median 0.0160 %, largest error 0.0844 % of the input limit
[demo] C4a authors' flight logs, N=15, below 2 ms: pass - 4 logs, largest latency 1075 us (the authors' data, not measured here)
[demo] C4b figure eight in OUR simulation (stand-in): pass - 7 runs, at most 4 iterations
[demo] RESULT: FAIL (7 of 9 checks)
```

### Instructions per iteration and Fig. 3

| Problem | TinyMPC, instructions | OSQP, instructions | Ratio | Fig. 3, TinyMPC / OSQP, µs | Ratio in Fig. 3 |
|---|---|---|---|---|---|
| n=4 | 8717 | 61084 | 7.01 | 18.7 / 130.9 | 7.00 |
| n=8 | 19583 | 121250 | 6.19 | 39.6 / 257.5 | 6.50 |
| n=12 | 32386 | 200009 | 6.18 | 64.1 / 335.2 | 5.23 |
| n=16 | 47431 | 298013 | 6.28 | 92.1 / - | - |
| n=24 | 90866 | 548382 | 6.04 | 173.5 / - | - |
| n=28 | 145187 | 697656 | 4.81 | 291.9 / - | - |
| n=32 | 179259 | 867725 | 4.84 | 362.4 / - | - |
| m=4 | 24813 | 158751 | 6.40 | 50.2 / 310.9 | 6.19 |
| m=8 | 36270 | 189598 | 5.23 | 74.0 / 399.3 | 5.40 |
| m=12 | 44792 | 221194 | 4.94 | 91.3 / 464.0 | 5.08 |
| m=16 | 56619 | 251906 | 4.45 | 116.3 / 529.1 | 4.55 |
| m=20 | 71821 | 283177 | 3.94 | 147.0 / 592.5 | 4.03 |
| m=24 | 83117 | 313468 | 3.77 | 173.2 / - | - |
| m=28 | 106175 | 343730 | 3.24 | 225.5 / - | - |
| m=32 | 123939 | 374557 | 3.02 | 261.2 / - | - |
| N=4 | 9074 | 68457 | 7.54 | 17.5 / 146.0 | 8.34 |
| N=8 | 19782 | 128684 | 6.51 | 40.4 / 272.4 | 6.74 |
| N=12 | 30232 | 189175 | 6.26 | 61.4 / 398.6 | 6.49 |
| N=16 | 38371 | 248337 | 6.47 | 79.8 / 524.2 | 6.57 |
| N=30 | 73188 | 451575 | 6.17 | 151.6 / - | - |
| N=40 | 91887 | 594436 | 6.47 | 192.9 / - | - |
| N=50 | 119069 | 747202 | 6.28 | 243.1 / - | - |

Per iteration. Correlation with the times of Fig. 3: 0.999 (TinyMPC), 0.986 (OSQP).

- Largest ratio of the plotted means in Fig. 3: 8.34 (N=4). The 8.85x of the text is not one of the plotted points that we could read.
- Per **complete solve** the advantage in instructions is 1.7x to 7.8x (mean 4.4x), because TinyMPC often needs more iterations than OSQP. The
  paper compares iterations only. The tolerances differ too: OSQP 1e-3, TinyMPC 1e-4.

### Memory

| Program | Fig. 3, kB | PlatformIO formula, 1024 bytes | Variables + code, 1000 bytes | Bytes left in RAM1 |
|---|---|---|---|---|
| TinyMPC n=4 | 386.7 | 364.4 (-5.77 %) | 387.6 (+0.24 %) | 125344 |
| TinyMPC n=32 | 453.3 | 430.0 (-5.13 %) | 454.8 (+0.34 %) | 58720 |
| TinyMPC m=32 | 433.6 | 413.7 (-4.60 %) | 438.1 (+1.03 %) | 78432 |
| TinyMPC N=50 | 418.6 | 397.2 (-5.12 %) | 421.2 (+0.61 %) | 93408 |
| OSQP n=4 | 407.5 | 388.7 (-4.62 %) | 412.5 (+1.22 %) | 102144 |
| OSQP n=12 | 471.3 | 452.2 (-4.06 %) | 477.5 (+1.31 %) | 37152 |
| OSQP n=16 | 517.6 | 497.9 (-3.80 %) | 524.3 (+1.30 %) | -9696 |
| OSQP m=16 | 493.0 | 474.0 (-3.85 %) | 499.8 (+1.39 %) | 14784 |
| OSQP N=16 | 492.3 | 473.4 (-3.84 %) | 499.2 (+1.40 %) | 15424 |
| OSQP N=30 | 596.1 | 568.4 (-4.65 %) | 596.5 (+0.07 %) | -81888 |

A selection; the demo prints all 36 bars. All are within 10 % (worst 5.8 %) with PlatformIO's formula. A negative number means that the program does not fit.

- Fig. 3 minus our static variables (1000 bytes) is 315.4 kB for all 21 TinyMPC bars. Our code section is 316 to 320 kB. So the figure appears
  to show variables + code, in kB of 1000 bytes.
- For OSQP the same difference is 311 to 318 kB.
- In Fig. 3b the last two OSQP bars stand at the labels m=24 and 28, but they fit our builds for m=20 and 24 (difference 310.7 and 310.2 kB,
  against 297 and 296 at the labels). It looks like a shift in the plot. It does not change the conclusion.

### First control against Clarabel

| Problem | TinyMPC error, median / largest | TinyMPC converged | OSQP error, median / largest | OSQP converged |
|---|---|---|---|---|
| n=4 | 0.016 / 0.027 % | 190 of 190 | 2.039 / 7.023 % | 190 of 190 |
| n=8 | 0.000 / 0.003 % | 190 of 190 | 0.022 / 0.192 % | 189 of 190 |
| n=12 | 0.000 / 0.003 % | 190 of 190 | 0.021 / 0.200 % | 190 of 190 |
| n=16 | 0.000 / 0.003 % | 190 of 190 | 0.009 / 0.182 % | 190 of 190 |
| n=24 | 0.000 / 0.000 % | 190 of 190 | 0.022 / 0.053 % | 190 of 190 |
| n=28 | 0.000 / 0.003 % | 190 of 190 | 0.029 / 0.187 % | 188 of 190 |
| n=32 | 0.000 / 0.084 % | 154 of 190 | 0.017 / 0.223 % | 183 of 190 |
| m=4 | 0.000 / 0.003 % | 190 of 190 | 0.021 / 0.190 % | 190 of 190 |
| m=8 | 0.001 / 0.006 % | 190 of 190 | 0.075 / 2.151 % | 190 of 190 |
| m=12 | 0.004 / 0.022 % | 190 of 190 | 0.841 / 3.486 % | 190 of 190 |
| m=16 | 0.001 / 0.005 % | 190 of 190 | 0.063 / 0.611 % | 190 of 190 |
| m=20 | 0.001 / 0.003 % | 190 of 190 | 0.040 / 0.521 % | 190 of 190 |
| m=24 | 0.001 / 0.003 % | 190 of 190 | 0.003 / 0.178 % | 190 of 190 |
| m=28 | 0.002 / 0.008 % | 190 of 190 | 0.022 / 0.403 % | 190 of 190 |
| m=32 | 0.002 / 0.006 % | 190 of 190 | 0.012 / 0.046 % | 190 of 190 |
| N=4 | 0.000 / 0.003 % | 196 of 196 | 0.038 / 0.231 % | 196 of 196 |
| N=8 | 0.000 / 0.003 % | 192 of 192 | 0.009 / 0.167 % | 192 of 192 |
| N=12 | 0.000 / 0.001 % | 188 of 188 | 0.024 / 0.099 % | 188 of 188 |
| N=16 | 0.000 / 0.005 % | 184 of 184 | 0.062 / 1.250 % | 184 of 184 |
| N=30 | 0.000 / 0.003 % | 170 of 170 | 0.010 / 1.379 % | 167 of 170 |
| N=40 | 0.000 / 0.003 % | 160 of 160 | 0.000 / 0.189 % | 158 of 160 |
| N=50 | 0.000 / 0.003 % | 150 of 150 | 0.009 / 1.013 % | 149 of 150 |

Error in % of the input limit. OSQP uses a looser tolerance and its own problem, so this is no ranking.

### Crazyflie

The authors' flight logs (June 2023, so before the final firmware). **These are the authors' measurements, analysed again.** The horizon is
taken from the file name. The latency is from sensor reading to motor output, so it includes more than the solver.

| Log | Median latency | Largest latency |
|---|---|---|
| four logs with N=15 | 0.75 ms | 1.08 ms |
| one log with N=20 | 1.13 ms | 1.47 ms |
| three logs with PID | 0.49 ms | 0.50 ms |

At that date the controller did only 2 iterations per step, so the logs do not prove the paper's "at most 7 iterations under 2 ms".

Figure-eight controller in **our simulation** (stand-in):

| Lap | Steps | Iterations | Distance to the curve, RMS / largest | Largest speed | Largest tilt |
|---|---|---|---|---|---|
| about 4.7 s | 7020 | 2 or 4 | 0.01 / 0.04 m | 2.2 m/s | 26 degrees |
| about 2.8 s | 4212 | 2 or 4 | 0.14 / 0.31 m | 3.0 m/s | 44 degrees |

- Every step reached the tolerance. The motor delay changes almost nothing.
- The real flights in Fig. 4 stay further from the reference: RMS 0.19 m (5 s) and 0.25 m (3 s), read from the drawing.
- Our simulated drone is faster than the paper's (1.5 m/s and 20 degrees), so our model is no copy of the flight. The controllers that
  crash in the paper were not simulated.
- On an emulated Cortex-M4F one solve takes 112300 instructions on average (largest 112560).

## How to reproduce

```bash
git clone -b osrr-replication-icra2024 https://github.com/OpenSourceRoboticsRepos/TinyMPC__TinyMPC.git
cd TinyMPC__TinyMPC
docker build -t tinympc-icra24:demo .
docker run --rm tinympc-icra24:demo                              # everything, about 15 min
docker run --rm tinympc-icra24:demo docker/run_demo.sh memory    # one part
```

Parts: `quality`, `memory`, `speed`, `flightlogs`, `figure8`, and `obstacle` (not in the default run). To keep the text output, add
`-e OUT_DIR=/out -v <folder>:/out` (the folder must be writable by the container's user). The expected last line is `RESULT: FAIL`.

The branch `osrr-replication` of the same fork holds the replication of the ICRA 2026 paper: both papers share the repository.

## Limitations / notes

- **No hardware.** QEMU counts instructions. It models neither caches, memory speed nor dual issue, so its ratios are not speed-ups.
- **Written by us:** everything in `docker/`.
- **The two solvers do not get the same problem** in the authors' programs. The OSQP problem has one step more and a different
  terminal cost ((N-1)Q against the Riccati matrix). The extra step alone makes an OSQP iteration somewhat longer.
- **The noise is constant.** Both programs compute `float(rand() / RAND_MAX)`, an integer division, so every state gets -0.01 instead of
  random noise. It is the same for both solvers.
- `params_500hz.h` holds a model with a time step of 0.02 s, while the controller runs at 500 Hz. This may be intended, to look further ahead.
- The solver of the obstacle demo (169f9b9) projects `u` and not `u + y` for the input limits, unlike equation 17 of the paper and the benchmark
  program. This was only read in the code, not tested.

## Reviewer note (main session, 2026-12-23)

- **Computed again** from the output of the run with a separate script: instruction ratio 3.94 to 7.54 in the 12 cases that Fig. 3 shows for both solvers; correlation with Fig. 3 0.999 and 0.986; 1.65 to 7.76 (mean 4.44) per complete solve; 315.4 kB difference in all 21 TinyMPC bars. The two complete runs are identical.
- **How instructions are counted:** QEMU runs with `-icount shift=0`, so the timer advances by one fixed step per instruction, with a resolution of 40 instructions. Both solvers are built with the same compiler and the same flags (`-O2`, hardware floating point), which are set in `qemu_count.sh`.
- **Check C2b** fails because of the measure chosen in advance, not because of the paper's statement. The Teensy tool also counts the padding of the code section, and with it OSQP at n=16 is 9696 bytes too big. The paper's statement is supported.
- **Check C3a** asks more than the paper claims, which says nothing about convergence in every step. The controls stay accurate.
- Read in the source: `float(rand() / RAND_MAX)` in both programs, `max_iter = 4000`, OSQP tolerance 1e-3, and the size macros that most problem headers lack.
- The result stays **partial**: the main claim is a time on a Teensy board, and the flights need a Crazyflie.
