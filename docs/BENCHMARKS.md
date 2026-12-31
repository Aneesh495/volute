# Volute local script microbenchmark

The installed `volute bench` command measures repeated evaluation of a compiled Rhai script using fresh scopes. It is not an event ingestion, broker, distributed pipeline, CEP latency-percentile or memory-leak benchmark.

## Reproduce a local measurement

From the checked-out revision, record the revision, operating system, processor model, memory, Rust toolchain, workload and iteration count. Build using the same lockfile as CI. A simple arithmetic workload provides a stable smoke case; it does not simulate application events.

```sh
git rev-parse HEAD
rustc +1.88.0 --version
cargo +1.88.0 build --release --locked
printf 'let x = 17; x * x + 3\n' > /tmp/volute-arithmetic.rhai
./target/release/volute eval 'let x = 17; x * x + 3'
./target/release/volute bench /tmp/volute-arithmetic.rhai --iterations 100000
```

Repeat multiple independent invocations, including the same workload and iteration count, and retain raw stdout with machine metadata. Choose a longer iteration count if total runtime is too short for the timer or noisy environment to support a meaningful estimate. Do not compare figures from different hardware/toolchain/workload configurations as though only implementation changed.

## Measurement contract

In `src/cli/mod.rs::run_bench`, the script is compiled once with `compile_file`. Exactly 1,000 evaluations warm the process outside the measured interval. Each timed iteration constructs a new Rhai scope and evaluates the same AST; compilation is excluded. If a warmup or timed evaluation fails, the command returns an error rather than a throughput result. Zero iterations are rejected. If elapsed time is T nanoseconds and N is the number of completed timed evaluations, mean latency is T/N ns/op and throughput is N/(T×10⁻⁹) ops/sec. These are aggregate values, not a p50 or p99 distribution.

The file cache in `src/engine.rs` is an unbounded `RwLock<HashMap<String, AST>>` keyed by the caller's path string. A hit clones the AST; a miss compiles outside the read lock and inserts under the write lock. Concurrent misses can redundantly compile, and file changes are not automatically invalidated. The benchmark compiles once, rather than measuring repeated cache misses versus cache hits. It cannot establish a cache acceleration factor by itself.

Previous versions of this document listed reference throughput, tail latency, cache speedup and RSS figures without a matching archived raw workload/host receipt or the named cache API in current source. Those historical claims are not established by the current implementation, and are intentionally not presented as verified results. A future comparison must publish exact scripts, iterations, code revision, host and raw output; tail latency requires per-operation samples, sustained memory behavior requires explicit resident-set or allocation measurements, and end-to-end throughput requires an actual ingestion-to-output workload.

Native behavior and reproducibility are evaluated separately: the checked-in standard suite, independent temporal-replay corpus and detached source-kit checks validate functional behavior, without drawing performance conclusions.
