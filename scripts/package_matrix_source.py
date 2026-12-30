#!/usr/bin/env python3
"""Create deterministic source-only tar for the finite Rhai matrix module."""
import hashlib
import io
import sys
import tarfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
files = sorted([
    "docs/MATRIX_FACTOR.md",
    "lib/core/matrix.rhai",
    "lib/testing/assert.rhai",
    "scripts/package_matrix_source.py",
    "scripts/verify_matrix_cli.py",
    "tests/matrix_fixtures/lu_oracle.rhai",
    "tests/test_matrix.rhai",
    "tests/test_matrix_lu_left.rhai",
    "tests/test_matrix_lu_right.rhai",
    "tests/test_matrix_lu_positive.rhai",
    "tests/test_matrix_lu_scale.rhai",
    "tests/test_matrix_solve.rhai",
])
data = {name: (root / name).read_bytes() for name in files}
data["MANIFEST.sha256"] = "".join(f"{hashlib.sha256(value).hexdigest()}  {name}\n"
                                       for name, value in data.items()).encode()
with tarfile.open(sys.argv[1], "w", format=tarfile.USTAR_FORMAT) as archive:
    for name, value in sorted(data.items()):
        info = tarfile.TarInfo(name)
        info.size = len(value)
        info.mtime = 0
        info.uid = info.gid = 0
        info.mode = 0o644
        archive.addfile(info, io.BytesIO(value))
print(hashlib.sha256(Path(sys.argv[1]).read_bytes()).hexdigest())
