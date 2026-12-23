// Dynamic obstacle avoidance with the authors' solver of September 2023 (branch demos/avoid-stick-plane-constraint)
// and the parameters and constraint construction of their stick-avoidance controller (branch demos/avoid-stick).
// STAND-IN: the plant is the authors' own linear 50 Hz model, driven directly by the first control of the MPC.
// On the drone the MPC ran at 100 Hz and its last predicted state was the set point of the firmware's PID controller.
// The obstacle's path and speed are ours; the authors' host script that sent them is not released.
// INCONCLUSIVE: in this set-up the drone does not avoid the sphere. This is no evidence about the authors' flight.
// Usage: obstacle <use constraint 0|1> <iterations per step> <speed m/s> <vertical offset m> <side offset m>
#include <tinympc/admm.hpp>

#include <cstdio>
#include <cstdlib>

#include "quadrotor_50hz_params_constrained.hpp"
#include "quadrotor_50hz_params_unconstrained.hpp"

using Eigen::Map;
using Eigen::Matrix;
using Eigen::RowMajor;

template <int R, int C>
Matrix<tinytype, R, C> rows(tinytype *data) { return Map<Matrix<tinytype, R, C, RowMajor>>(data); }

#define LOAD(i, kind)                                                       \
    cache.Adyn[i] = rows<NSTATES, NSTATES>(Adyn_##kind##_data);             \
    cache.Bdyn[i] = rows<NSTATES, NINPUTS>(Bdyn_##kind##_data);             \
    cache.rho[i] = rho_##kind##_value;                                      \
    cache.Kinf[i] = rows<NINPUTS, NSTATES>(Kinf_##kind##_data);             \
    cache.Pinf[i] = rows<NSTATES, NSTATES>(Pinf_##kind##_data);             \
    cache.Quu_inv[i] = rows<NINPUTS, NINPUTS>(Quu_inv_##kind##_data);       \
    cache.AmBKt[i] = rows<NSTATES, NSTATES>(AmBKt_##kind##_data);           \
    cache.coeff_d2p[i] = rows<NSTATES, NINPUTS>(coeff_d2p_##kind##_data);   \
    params.Q[i] = Map<tiny_VectorNx>(Q_##kind##_data);                      \
    params.Qf[i] = Map<tiny_VectorNx>(Qf_##kind##_data);                    \
    params.R[i] = Map<tiny_VectorNu>(R_##kind##_data)

static tiny_cache cache;
static tiny_params params;
static tiny_problem problem;

int main(int argc, char **argv) {
    if (argc < 6) return 2;
    const bool avoid = std::atoi(argv[1]) != 0;
    const int iterations = std::atoi(argv[2]);
    const float speed = std::atof(argv[3]), dz = std::atof(argv[4]), dx = std::atof(argv[5]);
    const float radius = 0.5f, hover = 0.583f, dt = 0.02f;
    LOAD(0, unconstrained);
    LOAD(1, constrained);
    params.cache = cache;
    params.u_min.setConstant(-hover);
    params.u_max.setConstant(1 - hover);
    tiny_VectorNx goal = tiny_VectorNx::Zero();
    goal(2) = 1.5f;
    params.Xref = goal.replicate<1, NHORIZON>();
    params.Uref.setZero();
    problem.x = params.Xref;
    problem.x(0, 0) = dx;  // start beside the plane x = 0, so that the plane constraint has something to do
    problem.abs_tol = 0.001f;
    problem.max_iter = iterations;
    tiny_VectorNx state = problem.x.col(0);

    float clearance = 1e9f, plane = 0, away = 0, final_error = 0;
    int solved = 0, steps = 0;
    for (float t = 0; t < 6.0f; t += dt, ++steps) {
        Matrix<tinytype, 3, 1> centre(0, -1.5f + speed * t, 1.5f + dz), velocity(0, speed, 0);
        if (problem.cache_level == 0) { problem.y.setZero(); problem.g.setZero(); }
        problem.x.col(0) = state;
        const float distance = (state.head(3) - centre).norm();
        for (int i = 0; i < NHORIZON; ++i) {
            params.A_constraints[i].setZero();
            params.x_min[i].setConstant(-1000);
            params.x_max[i].setConstant(1000);
            if (!avoid) continue;
            const Matrix<tinytype, 3, 1> predicted = centre + distance * velocity.normalized() + velocity / 50 * i;
            const Matrix<tinytype, 3, 1> normal = (predicted - problem.x.col(i).head(3)).normalized();
            params.A_constraints[i].head(3) = normal.transpose();
            params.x_max[i](0) = normal.dot(centre - radius * normal);
        }
        problem.iter = 0;
        solve_admm(&problem, &params);
        solved += problem.status;
        const tiny_VectorNu u = problem.u.col(0).cwiseMin(1 - hover).cwiseMax(-hover);
        state = (cache.Adyn[0] * state + cache.Bdyn[0] * u).eval();
        const float gap = (state.head(3) - centre).norm() - radius;
        if (gap < clearance) clearance = gap;
        if (t > 1.0f && fabsf(state(0)) > plane) plane = fabsf(state(0));
        const float from_goal = (state - goal).head(3).norm();
        if (from_goal > away) away = from_goal;
        final_error = from_goal;
    }
    std::printf("OBSTACLE avoid=%d iterations=%d speed=%.1f dz=%.2f dx=%.2f N=%d steps=%d converged=%d clearance_m=%.3f "
                "furthest_from_hover_m=%.3f plane_deviation_after_1s_m=%.3f final_error_m=%.3f\n",
                avoid, iterations, speed, dz, dx, NHORIZON, steps, solved, clearance, away, plane, final_error);
    return 0;
}
