// Structured local event replay. The evaluator is the sole rule authority.
import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;

fn run(document) {
    let engine = cep::new_cep_engine();
    for rule in document.rules {
        let pat = if rule.kind == "absence" {
            if rule.contains("max_pending") {
                patterns::pattern_absence(rule.initial, rule.expected, rule.window_ms, rule.max_pending)
            } else {
                patterns::pattern_absence(rule.initial, rule.expected, rule.window_ms)
            }
        } else if rule.kind == "followed_by" {
            if rule.contains("max_pending") {
                patterns::pattern_followed_by(rule.first, rule.second, rule.window_ms, rule.max_pending)
            } else {
                patterns::pattern_followed_by(rule.first, rule.second, rule.window_ms)
            }
        } else if rule.kind == "count_threshold" {
            patterns::pattern_count_threshold(rule.target, rule.threshold, rule.window_ms)
        } else {
            throw "unsupported temporal rule";
        };
        engine = cep::register_pattern(engine, pat);
    }
    let rows = [];
    for step in document.steps {
        let result = if step.kind == "event" {
            cep::process_event(engine, #{ id: step.id, topic: step.topic, timestamp_ns: step.timestamp_ns })
        } else if step.kind == "tick" {
            cep::advance_to(engine, step.timestamp_ns)
        } else {
            throw "unsupported clock step";
        };
        engine = result[0];
        rows.push(#{ step: rows.len(), timestamp_ns: step.timestamp_ns, alerts: result[1] });
    }
    let pending = [];
    let sequences = [];
    for rule in engine.patterns {
        if rule.kind == "absence" {
            pending.push(#{ rule_id: rule.rule_id, pending: rule.pending.len() });
        } else if rule.kind == "followed_by" {
            let count = 0;
            for opening in engine.partial_matches { if opening.rule_id == rule.rule_id { count += 1; } }
            sequences.push(#{rule_id: rule.rule_id, pending: count});
        }
    }
    return #{schema_version: 1, steps: rows, last_timestamp_ns: engine.last_timestamp_ns, pending_absence: pending, pending_sequences: sequences};
}
