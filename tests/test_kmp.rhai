import "lib/core/kmp" as kmp;
import "lib/testing/assert" as test;

test::assert_eq(kmp::compute_lps("ababaca"), [0, 0, 1, 2, 3, 0, 1], "LPS failure links");
test::assert_eq(kmp::compute_lps(""), [], "empty LPS");
test::assert_eq(kmp::kmp_search("aaaaa", "aaa"), [0, 1, 2], "overlap matches");
test::assert_eq(kmp::kmp_search("é🙂é🙂é", "é🙂é"), [0, 2], "Unicode scalar offsets");

let text = "";
for i in 0..256 { text += "a"; }
let report = kmp::kmp_search_with_stats(text, "aaaaab");
test::assert_eq(report.matches, [], "repeated-prefix no false match");
test::assert_eq(report.pattern_reads, 6, "six pattern reads");
test::assert_eq(report.text_reads, 256, "256 text reads");
test::assert_eq(report.comparisons, 507, "actual failure-link comparisons");
