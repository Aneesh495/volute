import "lib/core/types" as types;
import "lib/core/collections" as col;
import "lib/core/strings" as str_mod;
import "lib/core/math" as m;
import "lib/core/time" as t;
import "lib/testing/assert" as test;

// 1. Types
test::assert(types::is_int(42), "is_int check");
test::assert(types::is_float(3.14), "is_float check");
test::assert(types::is_string("hello"), "is_string check");
test::assert(types::is_map(#{ a: 1 }), "is_map check");
test::assert_eq(types::to_float(10), 10.0, "to_float int");

// 2. Collections
let nums = [1, 2, 3, 4, 5, 6];
let evens = col::filter(nums, |x| x % 2 == 0);
test::assert_eq(evens.len(), 3, "filter evens count");
test::assert_eq(evens[0], 2, "first even");

let doubled = col::map([1, 2, 3], |x| x * 2);
test::assert_eq(doubled[1], 4, "doubled map");

let sum = col::fold(nums, 0, |acc, x| acc + x);
test::assert_eq(sum, 21, "sum fold");

let chunks = col::chunk(nums, 2);
test::assert_eq(chunks.len(), 3, "chunk count");
test::assert_eq(chunks[0][1], 2, "chunk content");

// 3. Strings
let padded = str_mod::pad_left("42", 5, "0");
test::assert_eq(padded, "00042", "pad_left check");
test::assert(str_mod::starts_with("volute_engine", "volute"), "starts_with");
test::assert(str_mod::ends_with("volute_engine", "engine"), "ends_with");
test::assert_eq(str_mod::to_kebab_case("hello_world foo"), "hello-world-foo", "kebab");

// 4. Math
test::assert_eq(m::clamp(15, 0, 10), 10, "clamp upper");
test::assert_eq(m::clamp(-5, 0, 10), 0, "clamp lower");
test::assert_eq(m::gcd(48, 18), 6, "gcd");
test::assert_eq(m::factorial(5), 120, "factorial");
test::assert_eq(m::combination(5, 2), 10, "combination 5C2");
// A binomial can fit signed 64 bits while its unreduced recurrence product cannot.
test::assert_eq(m::combination(66, 33), 7219428434016265740, "large representable central binomial");
test::assert_eq(m::combination(66, 32), 7007092303604022630, "large neighbouring binomial");
test::assert_eq(m::combination(66, 34), 7007092303604022630, "binomial symmetry");
test::assert_eq(m::combination(9223372036854775807, 1), 9223372036854775807, "maximum integer choose one");

// A representable result must not evaluate a discarded final square.
test::assert_eq(m::pow_int(3037000499, 1), 3037000499, "large base to power one");
test::assert_eq(m::pow_int(2, 62), 4611686018427387904, "representable large power");
test::assert_eq(m::pow_int(-2, 63), -9223372036854775807 - 1, "negative boundary power");
test::assert_eq(m::pow_int(8, 0), 1, "zero exponent");
test::assert_eq(m::pow_int(3, 7), 2187, "ordinary odd power");
test::assert_eq(m::pow_int(-3, 4), 81, "ordinary even power");


// The minimal common period may fit even when the modulus product does not.
test::assert_eq(m::lcm(4000000000, 6000000000), 12000000000, "common factor cancels before product");
test::assert_eq(m::lcm(9223372036854775807, 9223372036854775807), 9223372036854775807, "equal maximum period");
test::assert_eq(m::lcm(-4000000000, 6000000000), 12000000000, "signed common period");
test::assert_eq(m::lcm(0, 9223372036854775807), 0, "zero common period");
test::assert_eq(m::lcm(7, 13), 91, "coprime product period");
// Compare the least common positive multiple by direct enumeration.
for a in 1..=8 {
    for b in 1..=8 {
        let expected = 1;
        while expected % a != 0 || expected % b != 0 { expected += 1; }
        test::assert_eq(m::lcm(a, b), expected, "finite least-period oracle");
        test::assert_eq(m::lcm(-a, b), expected, "signed period oracle");
    }
}

// 5. Time
test::assert_eq(t::bucket_index(12500, 5000), 2, "bucket index");
test::assert_eq(t::align_to_bucket(12500, 5000), 10000, "align bucket");

 // Pure numerical fixtures for scaled norm and normalization.
test::assert_eq(m::vector_magnitude([3.0, 4.0]), 5.0, "ordinary vector magnitude");
test::assert_eq(m::vector_magnitude([1.0e300]), 1.0e300, "large finite norm");
test::assert(m::abs(m::vector_magnitude([1.0e-300]) / 1.0e-300 - 1.0) < 1.0e-12, "tiny finite norm ratio");
let big_unit = m::vector_normalize([1.0e308, -1.0e308]);
let tiny_unit = m::vector_normalize([1.0e-300, -1.0e-300]);
test::assert(m::abs(big_unit[0] - 0.7071067811865475) < 1.0e-12, "large normalized coordinate");
test::assert(m::abs(big_unit[1] + 0.7071067811865475) < 1.0e-12, "large negative coordinate");
test::assert(m::abs(tiny_unit[0] - 0.7071067811865475) < 1.0e-12, "tiny normalized coordinate");
test::assert(m::abs(tiny_unit[1] + 0.7071067811865475) < 1.0e-12, "tiny negative coordinate");
test::assert_eq(m::vector_normalize([0.0, 0.0]), [0.0, 0.0], "zero vector remains zero");
test::assert_eq(m::vector_magnitude([]), 0.0, "empty norm");

// Independent explicit binary-pair simulation, not a popcount operation.
for n in 0..=128 {
    let parts = [];
    for i in 0..n { parts.push(1); }
    let merges = 0;
    let value = 1;
    while value <= n {
        let matches = 0;
        for part in parts { if part == value { matches += 1; } }
        let pairs = matches / 2;
        let next = [];
        for part in parts { if part != value { next.push(part); } }
        if matches % 2 == 1 { next.push(value); }
        for i in 0..pairs { next.push(value * 2); }
        parts = next;
        merges += pairs;
        value *= 2;
    }
    let profile = m::partition_carry_profile(n);
    test::assert_eq(profile.retained, parts.len(), "partition retained parts vs direct pairs");
    test::assert_eq(profile.merged, merges, "partition binary carry vs direct pairs");
    let weight = 0;
    for part in parts { weight += part; }
    test::assert_eq(weight, n, "partition carries conserve weight");
}
let study = m::partition_carry_profile(34);
test::assert_eq(study.retained, 2, "34 unit parts compressed to two");
test::assert_eq(study.carries, [17, 8, 4, 2, 1], "exact carry trace");
let max_profile = m::partition_carry_profile(9223372036854775807);
test::assert_eq(max_profile.retained, 63, "full signed positive multiplicity");
test::assert_eq(max_profile.merged, 9223372036854775744, "no expanded list or intermediate multiplication");
let rejected = false;
try { m::partition_carry_profile(-1); } catch (err) { rejected = true; }
test::assert(rejected, "negative multiplicity rejected");


let signed_min = -9223372036854775807 - 1;
test::assert_eq(m::gcd(signed_min, 3), 1, "minimum integer and coprime divisor");
test::assert_eq(m::gcd(signed_min, -2), 2, "minimum integer and signed even divisor");
test::assert_eq(m::gcd(-1, signed_min), 1, "minimum integer and unit divisor");
test::assert_eq(m::gcd(0, -12), 12, "negative gcd magnitude");
let gcd_overflow = false;
try { m::gcd(signed_min, 0); } catch (err) { gcd_overflow = true; }
test::assert(gcd_overflow, "unrepresentable gcd is explicit");


// Nonfinite differences and invalid tolerances must not silently pass.
let inf = 1.0e308 * 1.0e308;
let nan = inf - inf;
for item in [[nan,0.0,1.0],[0.0,nan,1.0],[inf,inf,1.0],
             [0.0,0.0,nan],[0.0,0.0,inf],[0.0,0.0,-1.0e-30],
             [1.0e-30,0.0,0.0],[0.0,1.0e-30,0.0]] {
    let rejected = false;
    try { test::assert_near(item[0],item[1],item[2],"invalid numeric comparison"); }
    catch (err) { rejected = true; }
    test::assert(rejected,"nonfinite or out-of-tolerance assertion must fail");
}
test::assert_near(1.0,1.0,0.0,"exact equality remains valid");
test::assert_near(2.0,1.0,1.0,"inclusive tolerance remains valid");
test::assert_near(1.0e-30,0.0,1.0e-30,"tiny inclusive tolerance remains valid");

// Finite affine interpolation must not overflow a representable result.
let giant=1.0e308;
for item in [[-giant,giant,0.0,-1.0],[-giant,giant,0.25,-0.5],[-giant,giant,0.5,0.0],
             [-giant,giant,0.75,0.5],[-giant,giant,1.0,1.0],[giant,-giant,0.25,0.5]] {
    test::assert_near(m::lerp(item[0],item[1],item[2])/giant,item[3],1e-14,"finite extreme lerp");
}
let quantum=5e-324;
for item in [[1.0,2.0,0.5,2.0],[2.0,3.0,0.5,2.0],[1.0,3.0,0.25,2.0],
             [-3.0,-1.0,0.75,-2.0]] {
    let actual=m::lerp(item[0]*quantum,item[1]*quantum,item[2])/quantum;
    test::assert(math_exact_gt(actual,item[3]-0.25)&&math_exact_gt(item[3]+0.25,actual),"subnormal affine interpolation");
}
test::assert_eq(m::lerp(2,6,1),6,"integer endpoint");
test::assert_near(m::lerp(2.0,6.0,0.25),3.0,1e-14,"ordinary linear interpolation");


// Direct exact integer-valued oracle: all six permutations have the same
// represented products and exact sum, even when a small middle term is lost.
for delta in [-7.0,-2.0,-1.0,1.0,2.0,7.0] {
    let big=1.0e16;
    for terms in [[big,delta,-big],[big,-big,delta],[delta,big,-big],
                  [delta,-big,big],[-big,delta,big],[-big,big,delta]] {
        test::assert_near(m::vector_dot(terms,[1.0,1.0,1.0]),delta,0.0,"dot compensation preserves signed residual");
    }
}
test::assert_near(m::vector_dot([2.0,-3.0,4.0],[5.0,6.0,7.0]),20.0,0.0,"ordinary represented dot");
test::assert_near(m::vector_dot([],[]),0.0,0.0,"empty dot");
test::assert_near(m::vector_dot([1.0],[]),0.0,0.0,"mismatched dot semantics unchanged");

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
