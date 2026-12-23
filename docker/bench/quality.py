"""First control of TinyMPC and OSQP against the exact solution (Clarabel) of the problem each program solves.

TinyMPC program: N states, N-1 inputs, stage cost Q and R, terminal cost Pinf - rho I with linear term -Pinf xref
(both from its cached matrices). OSQP program: N+1 states, N inputs, terminal cost Qf = (N-1) Q.
Errors are in percent of the input limit (3)."""
import re
import sys

import clarabel
import numpy as np
from scipy import sparse

LIMIT = 3.0


def header_arrays(path):
    with open(path, encoding="utf-8") as file:
        text = file.read()
    arrays = {}
    for name, body in re.findall(r"(\w+)\[[^\]]*\]\s*=\s*\{([^}]*)\}", text):
        arrays[name] = np.array([float(v) for v in body.replace("\n", " ").split(",") if v.strip()])
    arrays["rho"] = float(re.search(r"rho_value = ([\d.e-]+)", text)[1])
    return arrays


class Exact:
    """min sum 1/2 x'Hx + h'x + 1/2 u'Ru, x[k+1] = A x[k] + B u[k], bounds on x and u; x[0] given."""

    def __init__(self, a, b, stage, last, r, points, limit_x=10000.0):
        n, m = b.shape
        self.n, self.m, self.points = n, m, points
        steps = points - 1
        self.cost = sparse.block_diag([sparse.kron(sparse.eye(steps), stage), last,
                                       sparse.kron(sparse.eye(steps), r)], format="csc")
        dyn_x = sparse.kron(sparse.eye(points), -sparse.eye(n)) + sparse.kron(sparse.eye(points, k=-1), a)
        dyn_u = sparse.kron(sparse.vstack([sparse.csc_matrix((1, steps)), sparse.eye(steps)]), b)
        size = points * n + steps * m
        free = sparse.eye(size, format="csr")[n:]  # the first state is fixed, so it has no bounds
        self.rows = sparse.vstack([sparse.hstack([dyn_x, dyn_u]), free, -free], format="csc")
        bound = np.concatenate([np.full(steps * n, limit_x), np.full(steps * m, LIMIT)])
        self.tail = np.concatenate([bound, bound])
        self.cones = [clarabel.ZeroConeT(points * n), clarabel.NonnegativeConeT(2 * len(bound))]
        self.settings = clarabel.DefaultSettings()
        self.settings.verbose = False
        self.settings.tol_gap_abs = self.settings.tol_gap_rel = self.settings.tol_feas = 1e-9

    def first_control(self, x0, linear):
        rhs = np.zeros(self.points * self.n)
        rhs[:self.n] = -x0
        q = np.concatenate([linear.ravel(), np.zeros((self.points - 1) * self.m)])
        result = clarabel.DefaultSolver(sparse.triu(self.cost, format="csc"), q, self.rows,
                                        np.concatenate([rhs, self.tail]), self.cones, self.settings).solve()
        start = self.points * self.n
        return np.array(result.x[start:start + self.m]), str(result.status)


def compare(label, path, exact, linear_of):
    data = np.loadtxt(path, usecols=range(1, 3 + exact.n + exact.m))
    iters, status, states, controls = data[:, 0], data[:, 1], data[:, 2:2 + exact.n], data[:, 2 + exact.n:]
    errors, bad, saturated = [], 0, 0
    for k, (x0, u) in enumerate(zip(states, controls)):
        best, state = exact.first_control(x0, linear_of(k))
        bad += state != "Solved"
        saturated += np.abs(best).max() > LIMIT - 1e-4
        errors.append(np.abs(u - best).max() / LIMIT * 100)
    print(f"QUALITY {label} steps={len(iters)} converged={int((status == 1).sum())} iters_mean={iters.mean():.1f} "
          f"iters_max={iters.max():.0f} err_median={np.median(errors):.4f}% err_max={max(errors):.4f}% "
          f"steps_at_limit={saturated} clarabel_not_solved={bad}", flush=True)


def main():
    problem, folder, tiny_file, osqp_file = sys.argv[1:5]
    d = np.load(folder + "/rand_prob_osqp_params.npz")
    a, b, q, r, qf, ref = d["A"], d["B"], d["Q"], d["R"], d["Qf"], d["x_bar"]
    horizon, n = int(d["Nh"]), int(d["nx"])
    h = header_arrays(folder + "/rand_prob_tinympc_params.hpp")
    pinf = h["Pinf_data"].reshape(n, n)

    def tiny_linear(k):
        linear = -ref[k:k + horizon] @ q
        linear[-1] = -pinf @ ref[k + horizon - 1]
        return linear

    def osqp_linear(k):
        linear = -ref[k:k + horizon + 1] @ q
        linear[-1] = -qf @ ref[k + horizon]
        return linear

    compare(f"tinympc {problem}", tiny_file, Exact(a, b, q, pinf - h["rho"] * np.eye(n), r, horizon), tiny_linear)
    compare(f"osqp {problem}", osqp_file, Exact(a, b, q, qf, r, horizon + 1), osqp_linear)


main()
