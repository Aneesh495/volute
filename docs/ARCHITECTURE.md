# Volute Architecture: Technical Deep-Dive

Volute embeds Rhai script evaluation in Rust, with a local sequential event pipeline and separate temporal evaluation modules.

This document describes the internal subsystems of Volute: the interpreter resource limits, the AST compilation cache, the value mapping bridge, the windowing mechanics, and the complex event processing pattern engine.

The following is a conceptual wider integration diagram, not an assertion that the external adapters, event bus or durable egress exist in the local runner.

```
                           +----------------------------------+
                           |       Inbound Event Stream       |
                           |   (Kafka, WebSocket, PCAP, IPC)  |
                           +-----------------+----------------+
                                             |
                                             v
                           +-----------------+----------------+
                           |        Volute Event Bus          |
                           |    Topic Demux & Timestamping    |
                           +-----------------+----------------+
                                             |
                     +-----------------------+-----------------------+
                     |                       |                       |
                     v                       v                       v
           +------------------+    +------------------+    +------------------+
           | Filter Pipeline  |    | Window Aggregator|    |  CEP State Graph |
           |  (Rhai Sandboxed)|    |  (Tumbling/Slide)|    |  (Temporal NFA)  |
           +---------+--------+    +---------+--------+    +---------+--------+
                     |                       |                       |
                     +-----------------------+-----------------------+
                                             |
                                             v
                           +-----------------+----------------+
                           |     Enriched Reactive Alert      |
                           |   (gRPC, Webhook, Disk WAL)      |
                           +----------------------------------+
```

---

## 1. Sandboxed Engine Subsystem

Volute executes domain business logic, cryptographic verification, and state transitions inside an isolated Rhai runtime environment. The engine is configured with explicit interpreter resource limits:

1. **Recursion and Expression Depth**:
   Rhai expression depth limits bound nested expression parsing:
   ```rust
   engine.set_max_expr_depths(256, 256);
   ```

2. **Operation Budgets**:
   The engine limits interpreted operations for an evaluation:
   ```rust
   engine.set_max_operations(500_000);
   ```

3. **Filesystem and OS Isolation**:
   The configured engine exposes native packages and a file-based module resolver. Interpreter limits are not an OS-level isolation guarantee. Treat scripts and modules as trusted local inputs unless separately isolated.

---

## 2. AST Compilation and Caching Layer

Compiling a script from source text to an Abstract Syntax Tree (AST) involves lexical analysis, parsing, and semantic validation. In stream processing environments where thousands of events arrive per second, compiling the script per event would create unacceptable CPU overhead.

Volute utilizes a concurrent `RwLock<HashMap<String, AST>>` cache inside `VoluteEngine`:

```
 [Script Text] -> [Compile & Parse] -> [Store in AST Cache]
                                              |
 [Inbound Event] ----------------------> [Execute AST] -> [Output]
```

- **Cache Hit**: Lock is acquired in read mode (`read()`), bypassing parser passes completely.
- **Cache Miss**: The read lock is released before compilation; the resulting AST is inserted under a write lock. Competing misses can duplicate work. The path-string cache has no LRU bound or automatic file-change invalidation.

---

## 3. Rust-Rhai Value Bridge

The Volute value bridge translates between Rust's strongly typed `Event` payload representation and Rhai's dynamic runtime `Dynamic` values.

### Type Translation Matrix

| Rust EventValue | Rhai Native Type | Memory Semantics |
| :--- | :--- | :--- |
| `EventValue::Null` | `()` (Unit) | Zero-copy |
| `EventValue::Bool(b)` | `bool` | Primitive copy (1 byte) |
| `EventValue::Int(i)` | `i64` | Primitive copy (8 bytes) |
| `EventValue::Float(f)` | `f64` | Primitive copy (8 bytes) |
| `EventValue::String(s)` | `ImmutableString` | Heap allocated string ref |
| `EventValue::Array(v)` | `rhai::Array` | Vector of `Dynamic` elements |
| `EventValue::Map(m)` | `rhai::Map` | Key-value dictionary |

### Copy-on-Write and Arena Allocation

Rhai passes maps and arrays by value (copy-on-write). Mutating an item inside a deeply nested map creates a local clone unless properly structured.

For data structures that require high-frequency pointer mutations (e.g. Radix Tries, B-trees, or Directed Graphs), Volute employs an **Arena Index Pattern**:

```
Arena Vector: [ Node 0, Node 1, Node 2, Node 3, ... ]
Node 0: { children: { "a": 1, "b": 2 }, value: () }
Node 1: { children: { "p": 3 }, value: 100 }
```

By referencing array indices rather than direct references, mutations occur through direct indexing without deep tree cloning.

---

## 4. Pipeline Topology and Windowing Mechanics

The local `PipelineRunner::process` executes filter, transform and tap stages sequentially and may stop early. Window buffers and temporal modules are separate building blocks:

```
[Inbound Event] -> [Stage: Filter] -> [Stage: Transform] -> [Stage: Window] -> [Output]
```

### Window Implementations (`src/pipeline/window.rs`)

1. **Tumbling Windows**:
   The current buffer uses a caller-event-established millisecond origin. It appends the boundary-triggering event before flushing and resets the origin to that event's time; this is not aligned wall-clock tumbling-bucket assignment.

2. **Sliding Windows**:
   Overlapping time intervals defined by window length and slide duration. Old events are evicted once they fall behind `current_timestamp - window_size`.

3. **Count Windows**:
   Fixed-size buffers that trigger when the event count reaches the threshold `N`, regardless of wall-clock time.

---

## 5. Complex Event Processing (CEP) State Engine

The CEP engine (`lib/cep/evaluator.rhai`) evaluates temporal sequences across streaming events:

- `FOLLOWED_BY`: Event A followed by Event B within duration T.
- `NOT`: Absence of an expected confirmation event within duration T.
- `COUNT_THRESHOLD`: At least N matching events within time window W.

The implemented rules use explicit per-rule state and ordered opening candidates. See [sequence semantics](CEP_SEQUENCES.md), [absence semantics](CEP_ABSENCE.md), [count thresholds](CEP_THRESHOLDS.md), and [local replay](CEP_REPLAY.md). These rules do not establish arbitrary multi-event NFA composition, distributed delivery or persistent state.
