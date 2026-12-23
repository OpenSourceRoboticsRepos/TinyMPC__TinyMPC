#!/bin/bash
# Usage: docker/run_demo.sh all|quality|memory|speed|flightlogs|figure8|obstacle
# "all" leaves out obstacle: that stand-in is inconclusive (see docker/crazyflie/obstacle.cpp).
# Text output goes to the screen and to $OUT_DIR/<part>.txt.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BENCH=${BENCH_DIR:-/opt/bench}
FIRMWARE=${FIRMWARE_DIR:-/opt/firmware}
OLD=${TINYMPC2023_DIR:-/opt/tinympc2023}
OUT=${OUT_DIR:-$(mktemp -d)}
export PYTHONDONTWRITEBYTECODE=1 OMP_NUM_THREADS=1
mkdir -p "$OUT"
work() { mktemp -d; }

quality() { bash "$ROOT/docker/bench/quality.sh" "$BENCH" "$(work)" ${PROBLEM_LIST:-}; }
memory() { bash "$ROOT/docker/mcu/memory.sh" "$BENCH" "$(work)" ${PROBLEM_LIST:-}; }
speed() { bash "$ROOT/docker/mcu/qemu_count.sh" "$BENCH" "$(work)" ${PROBLEM_LIST:-}; }

flightlogs() { python3 "$ROOT/docker/crazyflie/flightlogs.py" "$FIRMWARE/tools/usdlog"; }
obstacle() { bash "$ROOT/docker/crazyflie/obstacle.sh" "$OLD" "$FIRMWARE" "$(work)"; }
figure8() { bash "$ROOT/docker/crazyflie/figure8.sh" "$FIRMWARE" "$(work)"; }

part() { echo "==== $1"; "$1" 2>&1 | tee "$OUT/$1.txt"; }
case "${1:-all}" in
  quality|memory|speed|flightlogs|figure8|obstacle) part "$1" ;;
  all)
    for p in quality memory speed flightlogs figure8; do part "$p"; done
    echo "==== verdict"
    python3 "$ROOT/docker/verdict.py" "$OUT" | tee "$OUT/verdict.txt" ;;
  *) echo "unknown part: $1" >&2; exit 2 ;;
esac
