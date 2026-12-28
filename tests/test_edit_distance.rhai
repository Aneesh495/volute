import "lib/core/strings" as str_mod;
import "lib/testing/assert" as test;

// Exact common flanks should not consume the engine operation budget on a
// one-symbol change, including Unicode suffixes and empty residuals.
let prefix = "";
let suffix = "";
for i in 0..128 {
    prefix += "a";
    suffix += "中";
}
test::assert_eq(str_mod::edit_distance(prefix+"x"+suffix,prefix+"y"+suffix),1,"one edit in long shared Unicode flanks");
test::assert_eq(str_mod::edit_distance(prefix+suffix,prefix+"😀"+suffix),1,"insert scalar inside long flanks");
test::assert_eq(str_mod::edit_distance(prefix+suffix,prefix+suffix),0,"identical long Unicode words");
test::assert_eq(str_mod::edit_distance("café","cafe"),1,"ordinary Unicode edit");
test::assert_eq(str_mod::edit_distance("abc","axc"),1,"ordinary flank substitution");
test::assert_eq(str_mod::edit_distance("abba","bbaa"),2,"nontrivial exact residual");
test::assert_eq(str_mod::edit_distance("","😀"),1,"empty versus scalar");
