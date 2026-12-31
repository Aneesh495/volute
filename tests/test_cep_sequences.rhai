import "lib/cep/pattern" as patterns;
import "lib/cep/evaluator" as cep;
import "lib/testing/assert" as test;

fn event(id, topic, timestamp) {
    return #{id: id, topic: topic, timestamp_ns: timestamp};
}

let state = cep::register_pattern(cep::new_cep_engine(), patterns::pattern_followed_by("a", "b", 2));
let out = cep::process_event(state, event("first", "a", 0));
state = out[0];
out = cep::process_event(state, event("late", "b", 2000001));
test::assert_eq(out[1].len(), 0, "one nanosecond outside the window must not match");

state = cep::register_pattern(cep::new_cep_engine(), patterns::pattern_followed_by("a", "b", 2));
out = cep::process_event(state, event("first", "a", 999999));
state = out[0];
out = cep::process_event(state, event("second", "b", 1000000));
test::assert_eq(out[1].len(), 1, "submillisecond crossing matches");
test::assert_eq(out[1][0].elapsed_ms, 0, "elapsed milliseconds floor duration, not endpoints");
test::assert_eq(out[1][0].elapsed_ns, 1, "exact elapsed nanoseconds");
test::assert_eq(out[1][0].rule_id, 0, "stable rule identity");

let pat = patterns::pattern_followed_by("a", "b", 2);
pat.max_pending = 2;
state = cep::register_pattern(cep::new_cep_engine(), pat);
state = cep::register_pattern(state, patterns::pattern_followed_by("a", "b", 2));
out = cep::process_event(state, event("x", "a", 0));
state = out[0];
out = cep::process_event(state, event("y", "a", 1));
state = out[0];
let rejected = false;
try { cep::process_event(state, event("overflow", "a", 2)); }
catch (e) { rejected = true; }
test::assert(rejected, "per-rule capacity rejects rather than dropping a candidate");
out = cep::advance_to(state, 2000000);
state = out[0];
test::assert_eq(state.partial_matches.len(), 4, "inclusive deadline");
out = cep::advance_to(state, 2000001);
state = out[0];
test::assert_eq(state.partial_matches.len(), 2, "silent expiry on explicit clock");
test::assert_eq(out[1].len(), 0, "expired sequences are not absence alerts");
out = cep::process_event(state, event("b", "b", 2000001));
test::assert_eq(out[1].len(), 2, "surviving opening matches each rule");
test::assert_eq(out[1][0].rule_id, 0, "first registered rule");
test::assert_eq(out[1][1].rule_id, 1, "second registered rule");
test::assert_eq(out[1][0].first_event.id, "y", "correct surviving opening");
test::assert_eq(out[1][0].elapsed_ns, 2000000, "inclusive exact deadline");

state = cep::register_pattern(cep::new_cep_engine(), patterns::pattern_followed_by("a", "a", 0));
out = cep::process_event(state, event("x", "a", 9223372036854775807));
state = out[0];
test::assert_eq(out[1].len(), 0, "same-topic event cannot match itself");
out = cep::process_event(state, event("y", "a", 9223372036854775807));
test::assert_eq(out[1].len(), 1, "equal time ordered match near maximum");
test::assert_eq(out[1][0].first_event.id, "x", "earlier input wins");
test::assert_eq(out[0].partial_matches.len(), 1, "new opening remains");
for bad in [-1, 9223372036855, 1.5] {
    rejected = false;
    try { cep::register_pattern(cep::new_cep_engine(), patterns::pattern_followed_by("a", "b", bad)); }
    catch(e) { rejected = true; }
    test::assert(rejected, "invalid millisecond window");
}
for bad in [0, 4097] {
    pat.max_pending = bad;
    rejected = false;
    try { cep::register_pattern(cep::new_cep_engine(), pat); } catch(e) { rejected = true; }
    test::assert(rejected, "invalid pending bound");
}
print("Sequence boundary and capacity assertions passed");
