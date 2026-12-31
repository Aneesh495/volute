#!/usr/bin/env python3
"""Independent finite reference for the installed temporal replay command."""
import itertools
import json
import subprocess
import sys
import tempfile
from pathlib import Path

binary = Path(sys.argv[1]).resolve()
root = Path(__file__).resolve().parents[1]

def invoke(document, path, *, success=True):
    path.write_text(json.dumps(document), encoding="utf-8")
    proc = subprocess.run([str(binary), "cep-replay", str(path)], cwd=root,
                          text=True, capture_output=True, check=False)
    if success:
        assert proc.returncode == 0, proc.stderr
        return proc.stdout
    assert proc.returncode != 0 and not proc.stdout and proc.stderr

def expected(steps, window):
    # Recompute the complete history at every step rather than maintain pending state.
    rows = []
    for i, step in enumerate(steps):
        now = step["timestamp_ns"]
        previous = steps[:i]
        past_clock = previous[-1]["timestamp_ns"] if previous else -1
        projected = []
        for j, opening in enumerate(previous):
            if opening.get("topic") != "order":
                continue
            age = now - opening["timestamp_ns"]
            if age <= window or past_clock - opening["timestamp_ns"] > window:
                continue
            if any(item.get("topic") == "ack"
                   and item["timestamp_ns"] - opening["timestamp_ns"] <= window
                   for item in previous[j + 1:]):
                continue
            projected.append(("absence", 0, opening["id"], now))
        if step.get("topic") == "order":
            count = sum(item.get("topic") == "order"
                        and now - item["timestamp_ns"] <= window for item in previous)
            if count == 1:
                projected.append(("count_threshold", 1, step["id"], now))
        rows.append(projected)
    return rows

def project(receipt):
    return [[(a["pattern"], a["rule_id"],
              a["first_event"]["id"] if a["pattern"] == "absence" else a["event"]["id"],
              a["timestamp_ns"]) for a in row["alerts"]] for row in receipt["steps"]]

cases = outcomes = 0
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "trace.json"
    for topics in itertools.product(("order", "ack", "other"), repeat=3):
        for window_ms in (0, 1, 2):
            times = (0, 1_000_000, 2_000_000)
            steps = [{"kind": "event", "topic": topic, "id": str(i), "timestamp_ns": times[i]}
                     for i, topic in enumerate(topics)]
            steps += [{"kind": "tick", "timestamp_ns": 4_000_001}]
            doc = {"rules": [
                {"kind": "absence", "initial": "order", "expected": "ack", "window_ms": window_ms},
                {"kind": "count_threshold", "target": "order", "threshold": 2, "window_ms": window_ms},
            ], "steps": steps}
            output = invoke(doc, path)
            assert output == invoke(doc, path), "byte-stable replay"
            receipt = json.loads(output)
            assert project(receipt) == expected(steps, window_ms * 1_000_000), (doc, receipt)
            assert receipt["pending_absence"] == [{"rule_id": 0, "pending": 0}]
            assert receipt["last_timestamp_ns"] == 4_000_001
            cases += 1
            outcomes += len(steps)
    assert cases == 81 and outcomes == 324
    for invalid in [
        {"rules": [], "steps": []},
        {"rules": [{"kind": "count_threshold", "target": "item", "threshold": 1, "window_ms": 0}],
         "steps": [{"kind": "tick", "timestamp_ns": -1}]},
        {"rules": [{"kind": "absence", "initial": "item", "expected": "done", "window_ms": 0, "max_pending": 0}],
         "steps": []},
        {"rules": [{"kind": "count_threshold", "target": "", "threshold": 1, "window_ms": 0}], "steps": []},
    ]:
        invoke(invalid, path, success=False)
print(f"Verified {cases} independent replay traces, {outcomes} clock outcomes and four rejected documents.")
