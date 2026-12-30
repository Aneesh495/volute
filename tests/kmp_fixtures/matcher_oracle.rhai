import "lib/core/kmp" as kmp;
import "lib/testing/assert" as test;

fn literal_matches(text, pattern) {
    let result = [];
    if pattern.len() == 0 || text.len() < pattern.len() { return result; }
    for i in 0..=(text.len() - pattern.len()) {
        if text.sub_string(i, pattern.len()) == pattern { result.push(i); }
    }
    return result;
}

// Each independent shard respects the application's normal Rhai operation ceiling.
fn verify_kmp_shard(shard) {
    // Enumerate all binary strings up to length six, all patterns up to four.
    let texts = [""];
    let layer = [""];
    for size in 1..=6 {
        let next = [];
        for value in layer { next.push(value + "a"); next.push(value + "b"); }
        for value in next { texts.push(value); }
        layer = next;
    }
    let patterns = [];
    for value in texts {
        if value.len() <= 4 { patterns.push(value); }
    }
    for index in 0..texts.len() {
        if index % 8 != shard { continue; }
        let value = texts[index];
        for pattern in patterns {
            let report = kmp::kmp_search_with_stats(value, pattern);
            test::assert_eq(report.matches, literal_matches(value, pattern), "literal matching");
            test::assert_eq(kmp::kmp_search(value, pattern), report.matches, "public path");
            if pattern.len() == 0 || value.len() < pattern.len() {
                test::assert_eq(report.text_reads, 0, "empty or oversized no work");
            } else {
                test::assert_eq(report.pattern_reads, pattern.len(), "one decode per pattern scalar");
                test::assert_eq(report.text_reads, value.len(), "one read per text scalar");
                test::assert(report.comparisons <= 2 * value.len(), "linear fallback comparison bound");
            }
        }
    }


}
