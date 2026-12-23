"""Summary of one problem: columns of the authors' print-out are norm, iterations, time (here: instructions)."""
import re
import sys

problem, folder = sys.argv[1:3]
line = f"QEMU {problem}"
for solver in ("tinympc", "osqp"):
    with open(f"{folder}/{solver}.{problem}.txt", encoding="utf-8", errors="replace") as file:
        text = file.read()
    rows = [(float(a), int(b), int(c)) for a, b, c in
            re.findall(r"^\s*(-?[\d.]+|nan|inf)\s+(\d+)\s+(\d+)\s*$", text, re.M)]
    if not rows or "HEAP" not in text:
        line += f" | {solver}: incomplete, {len(rows)} solves, {text[-60:]!r}"
        continue
    each = [c / b for _, b, c in rows if b]
    line += (f" | {solver} solves={len(rows)} iters_mean={sum(r[1] for r in rows) / len(rows):.1f}"
             f" iters_max={max(r[1] for r in rows)} per_iter_mean={sum(each) / len(each):.0f}"
             f" per_iter_min={min(each):.0f} per_iter_max={max(each):.0f}"
             f" per_solve_mean={sum(r[2] for r in rows) / len(rows):.0f}")
print(line, flush=True)
