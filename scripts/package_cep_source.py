#!/usr/bin/env python3
"""Deterministic source-only kit for the installed Rhai temporal CLI."""
import hashlib
import io
import sys
import tarfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
files = [
    "docs/CEP_ABSENCE.md",
    "docs/CEP_REPLAY.md",
    "docs/CEP_THRESHOLDS.md",
    "docs/CEP_SEQUENCES.md",
    "examples/cep_replay.json",
    "lib/cep/evaluator.rhai",
    "lib/cep/pattern.rhai",
    "lib/cep/replay.rhai",
    "lib/testing/assert.rhai",
    "scripts/package_cep_source.py",
    "scripts/verify_cep_replay_cli.py",
    "tests/cep_fixtures/absence_oracle.rhai",
    "tests/test_cep_absence.rhai",
    "tests/test_cep_absence_b.rhai",
    "tests/test_cep_absence_c.rhai",
    "tests/test_cep_thresholds.rhai",
    "tests/test_cep_sequences.rhai",
    "tests/test_cep_sequence_oracle.rhai"
]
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
