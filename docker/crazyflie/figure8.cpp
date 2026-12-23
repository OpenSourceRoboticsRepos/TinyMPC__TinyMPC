// The authors' figure-eight controller (firmware 4fbfd17e, included unchanged) in closed loop with OUR model of the
// quadrotor. The model is a stand-in for the flight: rigid body with quaternion attitude, thrust and torques linear in
// the motor commands with the gains of the authors' own B matrix (torque over inertia, so no gyroscopic term),
// no drag, perfect state measurement.
// Usage: figure8 <hold> <motor time constant in ms> <print every n steps, 0 = summary only>
//   hold: control steps per row of the reference. 3 (as committed) gives a lap of about 2.8 s, 5 gives 4.7 s.
#include "controller_tinympc.cpp"

#include <cstdio>
#include <cstdlib>

#ifndef STEPS_LIMIT
#define STEPS_LIMIT 1000000
#endif

namespace {
const float kModelStep = 0.02f;  // A(0,6): the step of the authors' linear model
const float kGravity = 9.81f;

struct Body {
    float p[3], v[3], q[4], w[3], motor[4];  // q = x y z w; motor = command minus trim
};

void derivative(const Body &s, Body &d) {
    float force = 0.0f, spin[3] = {0, 0, 0};
    for (int i = 0; i < 4; ++i) {
        force += B(8, i) / kModelStep * s.motor[i];
        for (int j = 0; j < 3; ++j) spin[j] += B(9 + j, i) / kModelStep * s.motor[i];
    }
    const float up = kGravity + force;
    const float x = s.q[0], y = s.q[1], z = s.q[2], w = s.q[3];
    for (int j = 0; j < 3; ++j) { d.p[j] = s.v[j]; d.w[j] = spin[j]; }
    d.v[0] = up * 2 * (x * z + w * y);
    d.v[1] = up * 2 * (y * z - w * x);
    d.v[2] = up * (1 - 2 * (x * x + y * y)) - kGravity;
    d.q[0] = 0.5f * (w * s.w[0] + y * s.w[2] - z * s.w[1]);
    d.q[1] = 0.5f * (w * s.w[1] + z * s.w[0] - x * s.w[2]);
    d.q[2] = 0.5f * (w * s.w[2] + x * s.w[1] - y * s.w[0]);
    d.q[3] = -0.5f * (x * s.w[0] + y * s.w[1] + z * s.w[2]);
}

Body moved(const Body &s, const Body &d, float h) {
    Body r = s;
    for (int j = 0; j < 3; ++j) { r.p[j] += h * d.p[j]; r.v[j] += h * d.v[j]; r.w[j] += h * d.w[j]; }
    for (int j = 0; j < 4; ++j) r.q[j] += h * d.q[j];
    return r;
}

void advance(Body &s, float h) {  // midpoint rule
    Body k1, k2;
    derivative(s, k1);
    derivative(moved(s, k1, h / 2), k2);
    s = moved(s, k2, h);
    const float n = sqrtf(s.q[0] * s.q[0] + s.q[1] * s.q[1] + s.q[2] * s.q[2] + s.q[3] * s.q[3]);
    for (float &c : s.q) c /= n;
}
}  // namespace

int main(int argc, char **argv) {
    const int hold = argc > 1 ? std::atoi(argv[1]) : 3;
    const float lag = argc > 2 ? std::atof(argv[2]) / 1000.0f : 0.0f;
    const int every = argc > 3 ? std::atoi(argv[3]) : 0;
    traj_hold = hold;
    controllerOutOfTreeInit();

    Body s = {};
    for (int j = 0; j < 3; ++j) s.p[j] = X_ref_data[0][j];
    s.q[3] = 1.0f;
    const int rows = T_ARRAY_SIZE(X_ref_data);
    // the committed end test compares a row index with rows * hold and would read past the table, so stop at its end
    const int total = (rows - 1) * hold < STEPS_LIMIT ? (rows - 1) * hold : STEPS_LIMIT;
    int histogram[16] = {0}, unsolved = 0, at_limit = 0, steps = 0;
    float path2 = 0, path_worst = 0, speed = 0, tilt = 0, sum2 = 0, worst = 0, worst_plane = 0, input_low = 1, input_high = 0;
    uint64_t cost_sum = 0, cost_max = 0, iterations = 0;
    bool crashed = false;
    for (int k = 0; k < total && !crashed; ++k) {
        control_t control = {};
        setpoint_t setpoint = {};
        setpoint.mode.z = modeAbs;
        sensorData_t sensors = {};
        state_t state = {};
        state.position.x = s.p[0]; state.position.y = s.p[1]; state.position.z = s.p[2];
        state.velocity.x = s.v[0]; state.velocity.y = s.v[1]; state.velocity.z = s.v[2];
        state.attitudeQuaternion.x = s.q[0]; state.attitudeQuaternion.y = s.q[1];
        state.attitudeQuaternion.z = s.q[2]; state.attitudeQuaternion.w = s.q[3];
        sensors.gyro.x = degrees(s.w[0]); sensors.gyro.y = degrees(s.w[1]); sensors.gyro.z = degrees(s.w[2]);
        controllerOutOfTree(&control, &setpoint, &sensors, &state, (uint32_t)(2 * k));
        ++steps;
        ++histogram[info.iter < 15 ? info.iter : 15];
        iterations += info.iter;
        unsolved += info.status_val != TINY_SOLVED;
        cost_sum += mpcTime;
        if (mpcTime > cost_max) cost_max = mpcTime;
        bool limit = false;
        float command[4];
        for (int i = 0; i < 4; ++i) {
            const float u = control.normalizedForces[i];
            if (u < input_low) input_low = u;
            if (u > input_high) input_high = u;
            limit |= u < 1e-4f || u > 1 - 1e-4f;
            command[i] = u - u_hover[i];  // assumes that the trim in the controller is right for the drone
        }
        at_limit += limit;
        for (int sub = 0; sub < 4; ++sub) {
            const float h = 0.002f / 4;
            for (int i = 0; i < 4; ++i) s.motor[i] = lag > 0 ? s.motor[i] + h / lag * (command[i] - s.motor[i]) : command[i];
            advance(s, h);
        }
        float e2 = 0, v2 = 0;
        for (int j = 0; j < 3; ++j) {
            const float e = s.p[j] - X_ref_data[k / hold][j];
            e2 += e * e;
            v2 += s.v[j] * s.v[j];
        }
        float near2 = 1e9f;  // distance to the reference curve, whatever the timing
        for (int row = 0; row < rows; row += 2) {
            const float dx = s.p[0] - X_ref_data[row][0], dy = s.p[1] - X_ref_data[row][1];
            if (dx * dx + dy * dy < near2) near2 = dx * dx + dy * dy;
        }
        path2 += near2;
        if (sqrtf(near2) > path_worst) path_worst = sqrtf(near2);
        const float e_plane = fabsf(s.p[2] - X_ref_data[k / hold][2]);
        if (e_plane > worst_plane) worst_plane = e_plane;
        const float cosine = 1 - 2 * (s.q[0] * s.q[0] + s.q[1] * s.q[1]);
        const float angle = degrees(acosf(cosine < -1 ? -1 : cosine > 1 ? 1 : cosine));
        sum2 += e2;
        if (sqrtf(e2) > worst) worst = sqrtf(e2);
        if (sqrtf(v2) > speed) speed = sqrtf(v2);
        if (angle > tilt) tilt = angle;
        crashed = !(e2 < 4.0f) || angle > 90.0f || s.p[2] < 0;
        if (every && k % every == 0)
            std::printf("POS %.3f %.3f %.3f %.3f ref %.3f %.3f\n", (double)(k * 0.002f), (double)s.p[0], (double)s.p[1],
                        (double)s.p[2], (double)X_ref_data[k / hold][0], (double)X_ref_data[k / hold][1]);
    }
    std::printf("FIG8 hold=%d motor_lag_ms=%.0f steps=%d of %d %s not_converged=%d iterations:", hold, (double)(lag * 1000),
                steps, total, crashed ? "CRASHED" : "completed", unsolved);
    for (int i = 0; i < 16; ++i) if (histogram[i]) std::printf(" %dx%d", histogram[i], i);
    std::printf(" rmse_m=%.3f worst_m=%.3f path_rmse_m=%.3f path_worst_m=%.3f height_error_m=%.3f speed_max=%.2f tilt_max_deg=%.1f command=[%.2f,%.2f] steps_at_limit=%d",
                (double)sqrtf(sum2 / steps), (double)worst,
                (double)sqrtf(path2 / steps), (double)path_worst, (double)worst_plane, (double)speed, (double)tilt, (double)input_low,
                (double)input_high, at_limit);
    if (cost_max) std::printf(" instructions_per_solve_mean=%lu max=%lu per_iteration=%lu", (unsigned long)(cost_sum / steps),
                              (unsigned long)cost_max, (unsigned long)(cost_sum / iterations));
    std::printf("\n");
    return 0;
}
