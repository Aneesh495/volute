import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;
import "lib/testing/assert" as test;

// Literal reference: independently examine every earlier opening event
// and every possible cancellation before the current clock step.
fn literal_expirations(topics, times, index, window_ns) {
    let ids = [];
    for j in 0..index {
        if topics[j] != "start" || times[index] - times[j] <= window_ns { continue; }
        if index > 0 && times[index - 1] - times[j] > window_ns { continue; }
        let cancelled = false;
        for k in (j + 1)..index {
            if topics[k] == "done" && times[k] - times[j] <= window_ns { cancelled = true; }
        }
        if !cancelled { ids.push(j.to_string()); }
    }
    return ids;
}

fn verify_range(first, stop) {
    let comparisons = 0;
    let times = [0, 0, 1000000, 2000000, 2000001, 4000002];
    for code in first..stop {
        let topics = [];
        let digits = code;
        for i in 0..5 {
            topics.push(["start", "done", "other"][digits % 3]);
            digits = digits / 3;
        }
        topics.push("tick");
        let state = cep::new_cep_engine();
        state = cep::register_pattern(state, patterns::pattern_absence("start", "done", 2));
        for i in 0..6 {
            let result = if topics[i] == "tick" {
                cep::advance_to(state, times[i])
            } else {
                cep::process_event(state, #{id: i.to_string(), topic: topics[i], timestamp_ns: times[i]})
            };
            state = result[0];
            let expected = literal_expirations(topics, times, i, 2000000);
            test::assert_eq(result[1].len(), expected.len(), "literal absence outcome count");
            for j in 0..expected.len() {
                test::assert_eq(result[1][j].first_event.id, expected[j], "literal opening identity");
                test::assert_eq(result[1][j].rule_id, 0, "stable absence rule identity");
                test::assert_eq(result[1][j].timestamp_ns, times[i], "observation clock");
            }
            comparisons += 1;
        }
    }
    test::assert_eq(comparisons, (stop - first) * 6, "literal comparisons executed");
    return comparisons;
}
