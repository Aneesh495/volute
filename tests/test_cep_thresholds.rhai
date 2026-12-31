import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;
import "lib/testing/assert" as test;

// Literal finite reference counts all target timestamps in the inclusive window.
fn literal_crossings(topics, times, threshold, window_ns) {
    let expected = [];
    for i in 0..topics.len() {
        let before = 0;
        for j in 0..i {
            if topics[j] == "item" && times[i] - times[j] <= window_ns {
                before += 1;
            }
        }
        let after = before + (if topics[i] == "item" { 1 } else { 0 });
        expected.push(if before < threshold && after >= threshold { 1 } else { 0 });
    }
    return expected;
}

let comparisons = 0;
for mask in 0..64 {
    let topics = [];
    let times = [0, 1000000, 2000000, 2000001, 4000000, 5000000];
    for i in 0..6 {
        topics.push(if ((mask >> i) & 1) == 1 { "item" } else { "other" });
    }
    for threshold in 1..4 {
        let engine = cep::new_cep_engine();
        engine = cep::register_pattern(engine, patterns::pattern_count_threshold("item", threshold, 2));
        let expected = literal_crossings(topics, times, threshold, 2000000);
        for i in 0..6 {
            let result = cep::process_event(engine, #{ id: i.to_string(), topic: topics[i], timestamp_ns: times[i] });
            engine = result[0];
            test::assert_eq(result[1].len(), expected[i], "independent crossing oracle");
            comparisons += 1;
        }
    }
}
test::assert_eq(comparisons, 1152, "literal comparisons executed");
print("Temporal threshold oracle: " + comparisons.to_string() + " event outcomes");

// Same topic rules must remain separate; an inclusive 2 ms deadline is exact.
let engine = cep::new_cep_engine();
engine = cep::register_pattern(engine, patterns::pattern_count_threshold("item", 2, 2));
engine = cep::register_pattern(engine, patterns::pattern_count_threshold("item", 3, 2));
let result = cep::process_event(engine, #{ id: "a", topic: "item", timestamp_ns: 0 });
engine = result[0];
result = cep::process_event(engine, #{ id: "b", topic: "item", timestamp_ns: 2000000 });
test::assert_eq(result[1].len(), 1, "inclusive deadline");
test::assert_eq(result[1][0].rule_id, 0, "stable rule identity");
engine = result[0];
result = cep::process_event(engine, #{ id: "c", topic: "item", timestamp_ns: 2000000 });
test::assert_eq(result[1].len(), 1, "only second rule crosses");
test::assert_eq(result[1][0].rule_id, 1, "independent rule identity");
engine = result[0];
result = cep::process_event(engine, #{ id: "d", topic: "item", timestamp_ns: 2000001 });
test::assert_eq(result[1].len(), 1, "expired old event permits new crossing");
test::assert_eq(result[1][0].rule_id, 1, "first rule was still above threshold");
engine = result[0];

let rejected = false;
try {
    cep::process_event(engine, #{ id: "late", topic: "item", timestamp_ns: 1 });
} catch (e) {
    rejected = true;
}
test::assert(rejected, "nonmonotone clock rejected");

let replay = cep::new_cep_engine();
replay = cep::register_pattern(replay, patterns::pattern_count_threshold("item", 2, 0));
let emitted = 0;
for i in 0..20 {
    let out = cep::process_event(replay, #{ id: i.to_string(), topic: "item", timestamp_ns: 0 });
    replay = out[0];
    emitted += out[1].len();
    test::assert(replay.patterns[0].timestamps.len() <= 2, "history bounded by threshold");
}
test::assert_eq(emitted, 1, "one alert during a continuous above-threshold burst");

for invalid in [0, 4097] {
    let invalid_failed = false;
    try {
        cep::register_pattern(cep::new_cep_engine(), patterns::pattern_count_threshold("item", invalid, 2));
    } catch (e) {
        invalid_failed = true;
    }
    test::assert(invalid_failed, "invalid count rule rejected");
}
