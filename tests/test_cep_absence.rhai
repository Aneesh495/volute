import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;
import "lib/testing/assert" as test;

import "tests/cep_fixtures/absence_oracle" as oracle;

let engine = cep::new_cep_engine();
engine = cep::register_pattern(engine, patterns::pattern_absence("start", "done", 2));
let out = cep::process_event(engine, #{ id: "a", topic: "start", timestamp_ns: 0 });
engine = out[0];
out = cep::process_event(engine, #{ id: "other", topic: "other", timestamp_ns: 2000001 });
test::assert_eq(out[1].len(), 1, "unrelated event must emit expired absence");
test::assert_eq(out[1][0].first_event.id, "a", "opening event identity");
engine = out[0];
out = cep::advance_to(engine, 3000000);
test::assert_eq(out[1].len(), 0, "expiration emitted only once");

let comparisons = oracle::verify_range(0, 81);
print("Temporal absence oracle A: " + comparisons.to_string() + " clock outcomes");

let state = cep::new_cep_engine();
state = cep::register_pattern(state, patterns::pattern_absence("start", "done", 2, 2));
state = cep::register_pattern(state, patterns::pattern_absence("start", "other", 2, 2));
let result = cep::process_event(state, #{id: "x", topic: "start", timestamp_ns: 0});
state = result[0];
result = cep::process_event(state, #{id: "y", topic: "start", timestamp_ns: 0});
state = result[0];
let rejected = false;
try { cep::process_event(state, #{id: "z", topic: "start", timestamp_ns: 0}); }
catch (e) { rejected = true; }
test::assert(rejected, "pending limit fails rather than dropping evidence");
result = cep::process_event(state, #{id: "done", topic: "done", timestamp_ns: 2000000});
state = result[0];
test::assert_eq(result[1].len(), 0, "exact inclusive boundary cancels");
result = cep::advance_to(state, 2000001);
test::assert_eq(result[1].len(), 2, "both pending openings expire in second rule");
test::assert_eq(result[1][0].rule_id, 1, "rule isolation");
test::assert_eq(result[1][1].first_event.id, "y", "stable order");
state = result[0];

for bad in [-1, 2000000] {
    let failed = false;
    try { cep::advance_to(state, bad); } catch (e) { failed = true; }
    test::assert(failed, "invalid clock rejected");
}
for bad_window in [-1, 9223372036855] {
    let failed = false;
    try { cep::register_pattern(cep::new_cep_engine(), patterns::pattern_absence("a", "b", bad_window)); }
    catch (e) { failed = true; }
    test::assert(failed, "invalid window rejected");
}
let same = cep::new_cep_engine();
same = cep::register_pattern(same, patterns::pattern_absence("item", "item", 0));
result = cep::process_event(same, #{id: "first", topic: "item", timestamp_ns: 0});
same = result[0];
result = cep::process_event(same, #{id: "second", topic: "item", timestamp_ns: 0});
same = result[0];
result = cep::advance_to(same, 1);
test::assert_eq(result[1].len(), 1, "same-topic input cancels previous, not itself");
test::assert_eq(result[1][0].first_event.id, "second", "same-time input order");

let near_max = cep::new_cep_engine();
near_max = cep::register_pattern(near_max, patterns::pattern_absence("a", "b", 1));
result = cep::process_event(near_max, #{id: "late", topic: "a", timestamp_ns: 9223372036854775806});
near_max = result[0];
result = cep::advance_to(near_max, 9223372036854775807);
test::assert_eq(result[1].len(), 0, "no overflowing deadline addition");
