#!/bin/bash
# The authors' benchmark loops on the PC, single precision as on the board; first control against Clarabel.
# Usage: quality.sh <bench dir> <work dir> [problems...]
set -eu
BENCH=$1; WORK=$2; shift 2
HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/../problems.sh"
mkdir -p "$WORK/h"; cd "$WORK/h"
T=$ICRA/teensy_tinympc_benchmark; O=$ICRA/teensy_osqp_benchmark
mkdir -p tiny osqp/include osqp/src osqp/lib; cp -r "$T/include" tiny/; cp -r "$O/lib/osqp" osqp/lib/
printf 'extern "C" { unsigned long micros(void) { return 0; } void setup(void); }\nint main() { setup(); return 0; }\n' > main.cpp
sed -e '1i #include "host.h"' -e 's|^\( *\)solve_admm(&problem, &params);|\1tiny_VectorNx xm = problem.x.col(0); solve_admm(\&problem, \&params); dump_step(xm.data(), NSTATES, problem.u.data(), NINPUTS, problem.iter, problem.status);|' \
  "$T/src/quadrotor_track_traj.cpp" > tiny.cpp
sed -e '1i #include "host.h"' -e 's|^\( *\)exitflag = osqp_solve(&osqp_data_solver);|&\n dump_step(x, NSTATES, osqp_data_solver.solution->x + (NHORIZON + 1) * NSTATES, NINPUTS, (int)osqp_data_solver.info->iter, (int)osqp_data_solver.info->status_val);|' \
  "$O/src/main.cpp" > osqp.cpp
grep -c dump_step tiny.cpp osqp.cpp
FLAGS="-O2 -w -I$HERE -I$HERE/../mcu/shim"
CPP="-std=gnu++17 -fpermissive -fno-exceptions"
OI="-Iosqp/lib/osqp/inc -Iosqp/lib/osqp/inc/public -Iosqp/lib/osqp/inc/private -Iosqp/include"
for p in ${*:-$PROBLEMS}; do
  put_tiny "$p" tiny
  g++ $FLAGS $CPP -Itiny/include -I"$T/lib/tinympc" tiny.cpp "$T/src/admm.cpp" main.cpp -o tiny.bin
  ./tiny.bin | grep STEP > "tinympc.$p.txt"
  put_osqp "$p" osqp
  for f in osqp/lib/osqp/src/*.c osqp/src/osqp_data_workspace.c; do gcc $FLAGS $OI -c "$f" -o "osqp/$(basename "$f" .c).o"; done
  g++ $FLAGS $CPP $OI osqp.cpp osqp/*.o main.cpp -o osqp.bin
  ./osqp.bin | grep STEP > "osqp.$p.txt"
  python3 "$HERE/quality.py" "$p" "$CASES/prob_$p" "tinympc.$p.txt" "osqp.$p.txt"
done
