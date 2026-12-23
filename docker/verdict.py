"""Compare the results with the paper and apply the pass criterion that was written before the first run.

Usage: verdict.py <folder with quality.txt memory.txt speed.txt flightlogs.txt figure8.txt>
The paper's values were read from the vector drawing of Fig. 3 (time per iteration in microseconds, memory in kB).
"""
import re
import sys
from pathlib import Path

import numpy as np

TIME = {
    "tinympc": {"nx": ([4, 8, 12, 16, 24, 28, 32], [18.7, 39.6, 64.1, 92.1, 173.5, 291.9, 362.4]),
                "nu": ([4, 8, 12, 16, 20, 24, 28, 32], [50.2, 74.0, 91.3, 116.3, 147.0, 173.2, 225.5, 261.2]),
                "Nh": ([4, 8, 12, 16, 30, 40, 50], [17.5, 40.4, 61.4, 79.8, 151.6, 192.9, 243.1])},
    "osqp": {"nx": ([4, 8, 12], [130.9, 257.5, 335.2]),
             "nu": ([4, 8, 12, 16, 20], [310.9, 399.3, 464.0, 529.1, 592.5]),
             "Nh": ([4, 8, 12, 16], [146.0, 272.4, 398.6, 524.2])},
}
# The labels of panel b skip m=20; the last two OSQP bars are taken at their labels (24 and 28)
MEMORY = {
    "tinympc": {"nx": ([4, 8, 12, 16, 24, 28, 32], [386.7, 391.6, 398.0, 406.0, 426.6, 439.2, 453.3]),
                "nu": ([4, 8, 12, 16, 24, 28, 32], [394.6, 398.6, 403.2, 408.2, 419.9, 426.5, 433.6]),
                "Nh": ([4, 8, 12, 16, 30, 40, 50], [391.0, 393.4, 395.8, 398.2, 406.6, 412.6, 418.6])},
    "osqp": {"nx": ([4, 8, 12, 16], [407.5, 434.0, 471.3, 517.6]),
             "nu": ([4, 8, 12, 16, 24, 28], [453.3, 466.2, 479.1, 493.0, 505.9, 518.8]),
             "Nh": ([4, 8, 12, 16, 30], [413.2, 439.6, 466.0, 492.3, 596.1])},
}


def flat(table):
    return {f"{axis}_{n}": value for axis, (sizes, values) in table.items() for n, value in zip(sizes, values)}


def read(folder, name):
    path = folder / f"{name}.txt"
    return path.read_text(encoding="utf-8", errors="replace") if path.exists() else ""


def number(text, key):
    found = re.search(rf"\b{key}=(-?[\d.]+)", text)
    return float(found[1]) if found else float("nan")


def show(name, passed, detail):
    print(f"[demo] {name}: {'pass' if passed else 'FAIL'} - {detail}")
    return bool(passed)


out = Path(sys.argv[1])
checks = []

speed = {"tinympc": {}, "osqp": {}}
for problem, tiny, osqp in re.findall(r"^QEMU (\S+) \| (.*?) \| (.*)$", read(out, "speed"), re.M):
    speed["tinympc"][problem] = number(tiny, "per_iter_mean")
    speed["osqp"][problem] = number(osqp, "per_iter_mean")
paper = {s: flat(TIME[s]) for s in TIME}
ratio = {}
print("problem  instructions per iteration (TinyMPC, OSQP, ratio)   Fig. 3 in us (TinyMPC, OSQP, ratio)")
for p in paper["tinympc"]:
    a, b = speed["tinympc"].get(p, np.nan), speed["osqp"].get(p, np.nan)
    c, d = paper["tinympc"][p], paper["osqp"].get(p, np.nan)
    print(f"{p:7s} {a:9.0f} {b:9.0f} {b / a:6.2f}   {c:7.1f} {d:7.1f} {d / c:6.2f}")
    if p in paper["osqp"]:
        ratio[p] = b / a
r = {s: np.corrcoef([speed[s].get(p, np.nan) for p in paper[s]], list(paper[s].values()))[0, 1] for s in paper}
best = max(ratio, key=lambda p: ratio[p])
checks.append(show("C1a TinyMPC cheaper per iteration", all(v > 1 for v in ratio.values()),
                   f"{sum(v > 1 for v in ratio.values())} of {len(ratio)} points"))
checks.append(show("C1b largest ratio at least 4.4", ratio[best] >= 4.4, f"{ratio[best]:.2f} at {best} (paper: 8.85 in time)"))
checks.append(show("C1c correlation with the times of Fig. 3", min(r.values()) >= 0.95,
                   f"TinyMPC {r['tinympc']:.4f}, OSQP {r['osqp']:.4f}"))

memory, loaded, spare = {}, {}, {}
for solver, problem, rest in re.findall(r"^MEM (\S+) (\S+) (.*)$", read(out, "memory"), re.M):
    memory[solver, problem] = number(rest, "pio_ram") / 1024
    loaded[solver, problem] = (number(rest, "variables") + number(rest, "code")) / 1000
    spare[solver, problem] = number(rest, "free")
error = {}
print("memory: PlatformIO formula in kB of 1024 bytes, Fig. 3, difference | for information: teensy_size variables + code "
      "in kB of 1000 bytes, difference | bytes left in RAM1")
for s in MEMORY:
    for p, value in flat(MEMORY[s]).items():
        got = memory.get((s, p), np.nan)
        error[s, p] = 100 * (got / value - 1)
        print(f"{s:8s} {p:6s} {got:7.1f} {value:7.1f} {error[s, p]:+6.2f} % | {loaded.get((s, p), np.nan):7.1f} "
              f"{100 * (loaded.get((s, p), np.nan) / value - 1):+6.2f} % | {spare.get((s, p), np.nan):8.0f}")
worst = max(error, key=lambda k: abs(error[k]) if np.isfinite(error[k]) else np.inf)
checks.append(show("C2a memory within 10 % of Fig. 3", all(abs(v) <= 10 for v in error.values()),
                   f"{sum(abs(v) <= 10 for v in error.values())} of {len(error)} bars, worst {error[worst]:+.2f} % at {worst}"))
o16, t32 = memory.get(("osqp", "nx_16"), np.nan), memory.get(("tinympc", "nx_32"), np.nan)
checks.append(show("C2b 512 kB limit", o16 > 512 and t32 < 512, f"OSQP n=16: {o16:.1f} kB, TinyMPC n=32: {t32:.1f} kB "
                   f"(teensy_size: {spare.get(('osqp', 'nx_16'), np.nan):.0f} and {spare.get(('tinympc', 'nx_32'), np.nan):.0f} bytes left)"))

rows = re.findall(r"^QUALITY (\S+) (\S+) (.*)$", read(out, "quality"), re.M)
open_steps = {(s, p): int(number(t, "steps") - number(t, "converged")) for s, p, t in rows}
missing = {k: v for k, v in open_steps.items() if v}
checks.append(show("C3a both solvers converge in every step", len(rows) == 44 and not missing,
                   f"{len(rows)} runs; steps without convergence in 4000 iterations: "
                   + (", ".join(f"{s} {p} {v}" for (s, p), v in missing.items()) or "none")))
tiny = [(number(t, "err_median"), number(t, "err_max")) for s, _, t in rows if s == "tinympc"]
medians, largest = max(v[0] for v in tiny), max(v[1] for v in tiny)
checks.append(show("C3b first control of TinyMPC against Clarabel", medians <= 1 and largest <= 5,
                   f"largest median {medians:.4f} %, largest error {largest:.4f} % of the input limit"))

logs = re.findall(r"^FLIGHTLOG (\S*mpc15\S*) (.*)$", read(out, "flightlogs"), re.M)
peak = max((number(t, "latency_us_max") for _, t in logs), default=np.nan)
checks.append(show("C4a authors' flight logs, N=15, below 2 ms", len(logs) == 4 and peak < 2000,
                   f"{len(logs)} logs, largest latency {peak:.0f} us (the authors' data, not measured here)"))
flights = re.findall(r"^FIG8 (.*)$", read(out, "figure8"), re.M)
iterations = max((int(n) for t in flights for n in re.findall(r"\d+x(\d+)", t)), default=99)
good = len(flights) == 7 and iterations <= 7 and all("completed" in t and "not_converged=0 " in t for t in flights)
checks.append(show("C4b figure eight in OUR simulation (stand-in)", good,
                   f"{len(flights)} runs, at most {iterations} iterations"))
print(f"[demo] RESULT: {'PASS' if all(checks) else 'FAIL'} ({sum(checks)} of {len(checks)} checks)")
sys.exit(0 if all(checks) else 1)
