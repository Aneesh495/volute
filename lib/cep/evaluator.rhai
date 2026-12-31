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
    pattern.rule_id = engine.patterns.len();
    engine.patterns.push(pattern);
    return engine;
}

// Process single event through CEP engine; returns [updated_engine, new_alerts]
fn process_event(engine, event) {
    if type_of(event.timestamp_ns) != "i64" || event.timestamp_ns < 0 || event.timestamp_ns < engine.last_timestamp_ns {
        throw "CEP requires nonnegative, nondecreasing event timestamps";
    }
    engine.last_timestamp_ns = event.timestamp_ns;
    let now_ms = event.timestamp_ns / 1000000;
    let new_alerts = [];

    // 1. Check existing partial matches
    let active_matches = [];
    for cand in engine.partial_matches {
        if now_ms - cand.start_time_ms > cand.window_ms {
            continue; // expired
        }
        if cand.kind == "followed_by" && event.topic == cand.second {
            new_alerts.push(#{
                pattern: "followed_by",
                first_event: cand.first_event,
                second_event: event,
                elapsed_ms: now_ms - cand.start_time_ms
            });
        } else {
            active_matches.push(cand);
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
            engine.partial_matches.push(#{
                kind: "followed_by",
                first: pat.first,
                second: pat.second,
                window_ms: pat.window_ms,
                start_time_ms: now_ms,
                first_event: event
            });
        }
    }

    return [engine, new_alerts];
}
