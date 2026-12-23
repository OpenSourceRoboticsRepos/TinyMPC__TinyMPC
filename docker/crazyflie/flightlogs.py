"""Latency and motion in the authors' micro-SD flight logs (real Crazyflie flights of June 2023, authors' data).

Usage: flightlogs.py <tools/usdlog of the firmware>
"15" and "20" in a file name are taken as the horizon; the logs themselves do not store it, nor the iteration count.
"""
import contextlib
import importlib.util
import io
import sys
from pathlib import Path

import numpy as np

LOGS = ["cmd_mpc", "cmd_mpc15_log", "cmd_mpc15_log4", "cmd_mpc15_minimal", "mpc15_minimal", "cmd_mpc20_log",
        "cmd_pid", "cmd_pid_log", "pid"]


def smooth(a, n=9):
    return np.convolve(a, np.ones(n) / n, "same")


folder = Path(sys.argv[1])
spec = importlib.util.spec_from_file_location("cfusdlog", folder / "cfusdlog.py")
decoder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(decoder)
for name in LOGS:
    with contextlib.redirect_stdout(io.StringIO()):
        d = decoder.decode(str(folder / name))["fixedFrequency"]
    t = d["timestamp"] / 1000
    velocity = [np.gradient(smooth(d["stateEstimate." + c]), t) for c in "xyz"]
    speed = np.linalg.norm(velocity, axis=0)[20:-20]
    latency = d["stabilizer.intToOut"]
    qx, qy = d["stateEstimate.qx"], d["stateEstimate.qy"]
    tilt = np.degrees(np.arccos(np.clip(1 - 2 * (qx**2 + qy**2), -1, 1)))
    print(f"FLIGHTLOG {name} samples={len(t)} duration_s={t[-1] - t[0]:.1f} latency_us_median={np.median(latency):.0f} "
          f"latency_us_max={latency.max():.0f} samples_at_or_over_2ms={(latency >= 2000).sum()} "
          f"speed_max={speed.max():.2f} tilt_max_deg={tilt.max():.1f}")
