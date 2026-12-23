# Sourced by the other scripts: problem instances of Fig. 3 and how to put one into the authors' projects.
# The nx_10 instance is in the authors' folder but not in the figure.
PROBLEMS="nx_4 nx_8 nx_12 nx_16 nx_24 nx_28 nx_32 nu_4 nu_8 nu_12 nu_16 nu_20 nu_24 nu_28 nu_32 Nh_4 Nh_8 Nh_12 Nh_16 Nh_30 Nh_40 Nh_50"
ICRA=$BENCH/ICRA_benchmarks
CASES=$ICRA/qp_mpc_problem/random_problems

put_tiny() {  # problem, project: the copies made by the authors' move_to_mcu_dir.py
  cp "$CASES/prob_$1"/rand_prob_tinympc_{params,xbar}.hpp "$2/include/problem_data/"
  cp "$CASES/prob_$1/constants.hpp" "$2/include/"
}

put_osqp() {  # problem, project
  local g=$CASES/prob_$1/generated_osqp_solver
  cp "$g/osqp_configure.h" "$2/lib/osqp/inc/"
  cp "$g/osqp_data_workspace.h" "$2/include/"
  cp "$g/osqp_data_workspace.c" "$2/src/"
  local h=$2/lib/osqp/inc/public/rand_prob_osqp_xbar.h
  cp "$CASES/prob_$1/rand_prob_osqp_xbar.h" "$h"
  # 20 of the 24 headers are older than the two sizes that main.cpp needs; same formulas as in gen_mpc_problem.py
  grep -q SIZE_Q "$h" || printf '\n#define SIZE_Q ((NHORIZON + 1) * NSTATES + NHORIZON * NINPUTS)\n#define SIZE_LU ((NHORIZON + 1) * NSTATES * 2 + NHORIZON * NINPUTS)\n' >> "$h"
}
