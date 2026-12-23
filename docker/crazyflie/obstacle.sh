#!/bin/bash
# Stand-in for the obstacle-avoidance flight. Usage: obstacle.sh <TinyMPC of September 2023> <firmware dir> <work dir>
set -eu
OLD=$1; FW=$2; WORK=$3
HERE=$(cd "$(dirname "$0")" && pwd)
STICK=b68e365747917b4e55846e29bc0780e0ac22e98e  # branch demos/avoid-stick, 2023-09-10
cd "$WORK"
cp -r "$OLD/src" src
sed -i 's/#define NHORIZON .*/#define NHORIZON 20/' src/tinympc/constants.hpp  # the paper's horizon for this flight
for f in constrained unconstrained; do
  git -C "$FW" show "$STICK:examples/controller_tinympc_eigen_task/src/quadrotor_50hz_params_$f.hpp" > "quadrotor_50hz_params_$f.hpp"
done
EIGEN=$(dirname "$(find "$OLD" -name Eigen.h | head -1)")
echo '#define DEBUG_PRINT(...) ((void)0)' > debug.h
g++ -O2 -w -fpermissive -std=gnu++17 -I. -Isrc -I"$EIGEN" "$HERE/obstacle.cpp" src/tinympc/admm.cpp -o obstacle
for dx in 0 0.05; do
  for speed in 0.5 1.0; do
    for dz in 0.1 -0.2; do
      ./obstacle 0 10 $speed $dz $dx
      ./obstacle 1 10 $speed $dz $dx
      ./obstacle 1 200 $speed $dz $dx
    done
  done
done
