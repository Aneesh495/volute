#!/usr/bin/env python3
"""Independent process-level acceptance for the local abstract matrix API."""
import json
import math
import subprocess
import sys
from pathlib import Path

binary = Path(sys.argv[1]).resolve()
root = Path(__file__).resolve().parents[1]

def evaluate(expression):
    cmd = [str(binary), "eval", 'import "lib/core/matrix" as mat; ' + expression]
    return subprocess.run(cmd, cwd=root, check=True, text=True, capture_output=True).stdout.strip()

def literal(matrix):
    return json.dumps(matrix, separators=(",", ":"))

def check(a, expected):
    b = [[sum(a[i][k] * expected[k][j] for k in range(len(a)))
          for j in range(len(expected[0]))] for i in range(len(a))]
    result = json.loads(evaluate(f"let r=mat::lu_solve({literal(a)},{literal(b)}); r.solution"))
    assert len(result) == len(expected)
    assert all(len(row) == len(expected[0]) for row in result)
    for actual, wanted in zip(result, expected):
        for x, y in zip(actual, wanted):
            assert math.isfinite(x) and math.isclose(x, y, rel_tol=1e-10, abs_tol=1e-10), (a, result, expected)

distinct = set()
for seed in range(24):
    a = [[((seed * (i + 1) * (j + 2) + i * 3 + j * 5) % 9) - 4
          for j in range(3)] for i in range(3)]
    for i in range(3):
        a[i][i] = 12 + i + seed
        assert abs(a[i][i]) > sum(abs(a[i][j]) for j in range(3) if i != j)
    distinct.add(literal(a))
    shift = seed % 3
    a = a[shift:] + a[:shift]
    wanted = [[((seed + i * 2 + j * 3) % 9) - 4 for j in range(2)] for i in range(3)]
    check(a, wanted)
assert len(distinct) == 24
invalid = [
    ("[[1,2],[2,4]]", "[[1],[2]]", "singular"),
    ("[[1,2]]", "[[1]]", "invalid"),
    ("[[1,0],[0,1]]", "[[1]]", "invalid"),
    ("[[1.0e-300]]", "[[1.0e300]]", "range"),
]
for a, b, expected in invalid:
    actual = evaluate(f"mat::lu_solve({a},{b}).status")
    assert actual == expected, (actual, expected)
print("Verified 24 independent native CLI systems, 144 solution coefficients and 4 rejected inputs.")
