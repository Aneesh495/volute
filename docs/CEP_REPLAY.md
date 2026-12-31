# Local temporal trace replay

Build the checked-in native binary with `cargo +1.88.0 build --release --locked`. From a checkout or unpacked source kit, run:

```sh
/path/to/volute cep-replay examples/cep_replay.json
```

The input is a JSON object with `rules` and ordered `steps`. It supports the verified `count_threshold`, `absence` and `followed_by` rules; an event has an id, topic and integer timestamp_ns, while an explicit tick has just timestamp_ns. See the fixture for the complete schema. Unknown fields/kinds are rejected. The input is bounded to 1 MiB, 1–32 rules, 256 steps and nonempty labels up to 128 UTF-8 bytes. The Rhai operation limit remains in force, so a permitted-sized but expensive trace can still fail; this is not an unbounded stream processor.

The Rust adapter parses data and binds it through a Rhai scope rather than generating executable expressions. Native Rhai constructs the rules, steps the clock and produces the receipt. The replay returns one JSON document only after all steps succeed; invalid input, backwards time or pending-limit overflow returns nonzero with no partial receipt. Each row records its step index, observation timestamp and newly emitted alerts; the final state includes the last clock and remaining absence and sequence counts. Identical inputs yield identical serialized receipts. End-of-input does not implicitly advance the clock, so an unresolved obligation remains pending rather than being reported as expired.

See [absence rules](CEP_ABSENCE.md), [count thresholds](CEP_THRESHOLDS.md) and [sequence matching](CEP_SEQUENCES.md) for exact semantics and complexity. The example produces two alerts: a count crossing at 1 ms and an absence observed at 2,000,001 ns. The later acknowledgement at 3 ms cancels the second opening at its inclusive deadline.

## Verification and source kit

`cargo +1.88.0 test --locked` exercises installed-process success, invalid documents, byte-stability, data-only string binding and a detached module directory. The standard Rhai suite exercises the independent count/absence references. `scripts/verify_cep_replay_cli.py /path/to/volute` independently enumerates 162 replay traces over three windows, 648 clock outcomes and six invalid documents. `python3 scripts/package_cep_source.py cep-source.tar` generates an exact source-module kit with a SHA-256 manifest, not a binary distribution or a complete Rust checkout. Unpack and verify with `sha256sum -c MANIFEST.sha256`, then rerun the native binary against `test tests` and the CLI oracle. The kit requires a compatible prebuilt Volute binary; there are no claims of public hosted replay, continuous ingestion, or distributed delivery.
