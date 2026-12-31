/*
 * Streaming Complex Event Processing (CEP) Match Evaluator
 *
 * Evaluates event streams against temporal patterns and emits correlation alerts.
 */

// Initialize CEP engine instance
fn new_cep_engine() {
    return #{
        patterns: [],
        partial_matches: [],
        alerts: [],
        last_timestamp_ns: -1
    };
}

// Register pattern into CEP engine
fn register_pattern(engine, pattern) {
    if pattern.kind == "count_threshold" {
        if type_of(pattern.threshold) != "i64" || pattern.threshold < 1 || pattern.threshold > 4096 {
            throw "count threshold must be an integer in 1..4096";
        }
        if type_of(pattern.window_ms) != "i64" || pattern.window_ms < 0 || pattern.window_ms > 9223372036854 {
            throw "count window is outside the nonnegative nanosecond range";
        }
        pattern.timestamps = [];
        pattern.window_ns = pattern.window_ms * 1000000;
    }
    if pattern.kind == "absence" {
        if type_of(pattern.window_ms) != "i64" || pattern.window_ms < 0 || pattern.window_ms > 9223372036854 {
            throw "absence window is outside the nonnegative nanosecond range";
        }
        if !pattern.contains("max_pending") { pattern.max_pending = 1024; }
        if type_of(pattern.max_pending) != "i64" || pattern.max_pending < 1 || pattern.max_pending > 4096 {
            throw "absence pending limit must be an integer in 1..4096";
        }
        pattern.window_ns = pattern.window_ms * 1000000;
        pattern.pending = [];
    }
    if pattern.kind == "followed_by" {
        if type_of(pattern.window_ms) != "i64" || pattern.window_ms < 0 || pattern.window_ms > 9223372036854 {
            throw "sequence window is outside the nonnegative nanosecond range";
        }
        if !pattern.contains("max_pending") { pattern.max_pending = 1024; }
        if type_of(pattern.max_pending) != "i64" || pattern.max_pending < 1 || pattern.max_pending > 4096 {
            throw "sequence pending limit must be an integer in 1..4096";
        }
        pattern.window_ns = pattern.window_ms * 1000000;
    }
    pattern.rule_id = engine.patterns.len();
    engine.patterns.push(pattern);
    return engine;
}

// Move the caller's monotone clock. An absence is observed strictly
// after its inclusive cancellation window, even without a new event.
// Subtraction avoids overflowing an absolute deadline near i64::MAX.
fn advance_to(engine, timestamp_ns) {
    if type_of(timestamp_ns) != "i64" || timestamp_ns < 0 || timestamp_ns < engine.last_timestamp_ns {
        throw "CEP requires nonnegative, nondecreasing event timestamps";
    }
    engine.last_timestamp_ns = timestamp_ns;
    let active = [];
    for cand in engine.partial_matches {
        if timestamp_ns - cand.first_event.timestamp_ns <= cand.window_ns {
            active.push(cand);
        }
    }
    engine.partial_matches = active;
    let alerts = [];
    for i in 0..engine.patterns.len() {
        let pat = engine.patterns[i];
        if pat.kind != "absence" { continue; }
        let surviving = [];
        for opening in pat.pending {
            let elapsed = timestamp_ns - opening.timestamp_ns;
            if elapsed > pat.window_ns {
                alerts.push(#{
                    pattern: "absence",
                    rule_id: pat.rule_id,
                    first_event: opening,
                    expected_topic: pat.expected,
                    elapsed_ns: elapsed,
                    timestamp_ns: timestamp_ns
                });
            } else {
                surviving.push(opening);
            }
        }
        pat.pending = surviving;
        engine.patterns[i] = pat;
    }
    return [engine, alerts];
}

// Process a single event; expire older openings before cancellation.
// An event at the exact deadline can still cancel. Same-topic events
// cancel earlier openings before creating their own opening.
fn process_event(engine, event) {
    let advanced = advance_to(engine, event.timestamp_ns);
    engine = advanced[0];
    let new_alerts = advanced[1];

    for i in 0..engine.patterns.len() {
        let pat = engine.patterns[i];
        if pat.kind != "absence" { continue; }
        if event.topic == pat.expected { pat.pending = []; }
        if event.topic == pat.initial {
            if pat.pending.len() >= pat.max_pending {
                throw "absence pending limit exceeded for rule " + pat.rule_id.to_string();
            }
            pat.pending.push(event);
        }
        engine.patterns[i] = pat;
    }

    // The clock has already expired old candidates. Preserve the original
    // global opening order, and count only the unmatched survivors.
    let active_matches = [];
    let pending_counts = [];
    for pat in engine.patterns { pending_counts.push(0); }
    for cand in engine.partial_matches {
        if event.topic == cand.second {
            let elapsed = event.timestamp_ns - cand.first_event.timestamp_ns;
            new_alerts.push(#{
                pattern: "followed_by",
                rule_id: cand.rule_id,
                first_event: cand.first_event,
                second_event: event,
                elapsed_ms: elapsed / 1000000,
                elapsed_ns: elapsed,
                timestamp_ns: event.timestamp_ns
            });
        } else {
            active_matches.push(cand);
            pending_counts[cand.rule_id] += 1;
        }
    }
    engine.partial_matches = active_matches;

    // Count rules keep only the threshold most recent target timestamps.
    // Any discarded timestamp is no newer than every retained timestamp,
    // so it cannot affect whether a later inclusive window reaches N.
    for i in 0..engine.patterns.len() {
        let pat = engine.patterns[i];
        if pat.kind != "count_threshold" { continue; }
        let history = pat.timestamps;
        while history.len() > 0 && event.timestamp_ns - history[0] > pat.window_ns {
            history.remove(0);
        }
        let above = history.len() >= pat.threshold;
        if event.topic == pat.target {
            if history.len() == pat.threshold { history.remove(0); }
            history.push(event.timestamp_ns);
            if !above && history.len() == pat.threshold {
                new_alerts.push(#{
                    pattern: "count_threshold",
                    rule_id: pat.rule_id,
                    threshold: pat.threshold,
                    matched_count_at_least: pat.threshold,
                    event: event,
                    timestamp_ns: event.timestamp_ns
                });
            }
        }
        pat.timestamps = history;
        engine.patterns[i] = pat;
    }

    // 2. Initiate new potential matches
    for pat in engine.patterns {
        if pat.kind == "followed_by" && event.topic == pat.first {
            if pending_counts[pat.rule_id] >= pat.max_pending {
                throw "sequence pending limit exceeded for rule " + pat.rule_id.to_string();
            }
            engine.partial_matches.push(#{
                kind: "followed_by",
                first: pat.first,
                second: pat.second,
                window_ms: pat.window_ms,
                window_ns: pat.window_ns,
                rule_id: pat.rule_id,
                start_time_ms: event.timestamp_ns / 1000000,
                first_event: event
            });
        }
    }

    return [engine, new_alerts];
}
