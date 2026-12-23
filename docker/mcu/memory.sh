#!/bin/bash
# Memory of the authors' Teensy programs for every problem of Fig. 3, built with PlatformIO.
# Usage: memory.sh <bench dir> <work dir> [problems...]
set -eu
BENCH=$1; WORK=$2; shift 2
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/../problems.sh"
for solver in tinympc osqp; do
  cp -r "$ICRA/teensy_${solver}_benchmark" "$WORK/$solver"
  sed -i 's/^platform = teensy$/platform = teensy@4.18.0/' "$WORK/$solver/platformio.ini"
  for p in ${*:-$PROBLEMS}; do
    if [ $solver = tinympc ]; then put_tiny "$p" "$WORK/tinympc"; else put_osqp "$p" "$WORK/osqp"; fi
    rm -f "$WORK/$solver"/.pio/build/*/firmware.*
    (cd "$WORK/$solver" && pio run -j2 > "$WORK/$solver.$p.log" 2>&1) || true
    python3 "$HERE/size_line.py" "$solver" "$p" "$WORK/$solver.$p.log" "$WORK/$solver"
  done
done
