import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;
import "lib/testing/assert" as test;

// Recompute from the literal prefix, rather than maintaining a candidate list.
fn expected(history, current, window) {
    let ids = [];
    for j in 0..history.len() {
        let opening = history[j];
        if opening.topic != "a" || current.timestamp_ns - opening.timestamp_ns > window { continue; }
        let consumed = false;
        for k in (j + 1)..history.len() {
            if history[k].topic == "b" { consumed = true; }
        }
        if !consumed { ids.push(opening.id); }
    }
    return ids;
}

let outcomes = 0;
for window in [0, 1, 2] {
    for first in ["a", "b", "other"] {
        for second in ["a", "b", "other"] {
            for third in ["a", "b", "other"] {
                let state = cep::register_pattern(cep::new_cep_engine(), patterns::pattern_followed_by("a", "b", window));
                let history = [];
                let topics = [first, second, third];
                let times = [999999, 1000000, 3000000];
                for i in 0..3 {
                    let current = #{id:i, topic:topics[i], timestamp_ns:times[i]};
                    let want = if current.topic == "b" { expected(history, current, window * 1000000) } else { [] };
                    let out = cep::process_event(state, current);
                    state = out[0];
                    test::assert_eq(out[1].len(), want.len(), "literal sequence cardinality");
                    for j in 0..want.len() {
                        test::assert_eq(out[1][j].first_event.id, want[j], "literal sequence opening order");
                        test::assert_eq(out[1][j].elapsed_ns, current.timestamp_ns - times[want[j]], "literal exact duration");
                    }
                    history.push(current);
                    outcomes += 1;
                }
                let out = cep::advance_to(state, 6000001);
                test::assert_eq(out[0].partial_matches.len(), 0, "explicit final expiration");
                test::assert_eq(out[1].len(), 0, "no expiration alert for a sequence");
                outcomes += 1;
            }
        }
    }
}
test::assert_eq(outcomes, 324, "complete finite sequence corpus");
print("Sequence literal oracle: " + outcomes.to_string() + " clock outcomes");
