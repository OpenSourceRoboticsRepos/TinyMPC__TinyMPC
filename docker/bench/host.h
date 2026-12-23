// Added to the authors' benchmark programs when they run on the PC: prints the measured state,
// the first control and the solver status of every step, with full precision.
#pragma once
#include <cstdio>
template <class T>
void dump_step(const T *x, int nx, const T *u, int nu, int iter, int status) {
    std::printf("STEP %d %d", iter, status);
    for (int i = 0; i < nx; ++i) std::printf(" %.9g", (double)x[i]);
    for (int i = 0; i < nu; ++i) std::printf(" %.9g", (double)u[i]);
    std::printf("\n");
}
