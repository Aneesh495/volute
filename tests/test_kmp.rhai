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

test::assert_eq(kmp::compute_lps("ababaca"), [0, 0, 1, 2, 3, 0, 1], "LPS failure links");
test::assert_eq(kmp::compute_lps(""), [], "empty LPS");
test::assert_eq(kmp::kmp_search("aaaaa", "aaa"), [0, 1, 2], "overlap matches");
test::assert_eq(kmp::kmp_search("é🙂é🙂é", "é🙂é"), [0, 2], "Unicode scalar offsets");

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
for value in texts {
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

let text = "";
for i in 0..256 { text += "a"; }
let report = kmp::kmp_search_with_stats(text, "aaaaab");
test::assert_eq(report.matches, [], "repeated-prefix no false match");
test::assert_eq(report.pattern_reads, 6, "six pattern reads");
test::assert_eq(report.text_reads, 256, "256 text reads");
test::assert_eq(report.comparisons, 507, "actual failure-link comparisons");
