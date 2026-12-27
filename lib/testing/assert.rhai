/*
 * Lightweight Assertion Library for Rhai Tests
 */

// Assert that condition is true
fn assert(condition, message) {
    if !condition {
        throw "Assertion failed: " + message;
    }
}

// Assert equality of two values
fn assert_eq(actual, expected, message) {
    if actual != expected {
        throw "Assertion failed: " + message + " (expected: " + expected.to_string() + ", got: " + actual.to_string() + ")";
    }
}

// Assert inequality of two values
fn assert_ne(actual, expected, message) {
    if actual == expected {
        throw "Assertion failed: " + message + " (did not expect: " + expected.to_string() + ")";
    }
}

// Assert floating point values are close within epsilon
fn assert_near(actual, expected, epsilon, message) {
    let a = actual * 1.0;
    let b = expected * 1.0;
    let tolerance = epsilon * 1.0;
    if !math_is_finite(a) || !math_is_finite(b) || !math_is_finite(tolerance)
        || math_exact_gt(0.0, tolerance) {
        throw "Assertion failed: " + message + " (expected finite values and nonnegative finite tolerance)";
    }
    let abs_diff = (a - b).abs();
    if !math_is_finite(abs_diff) || math_exact_gt(abs_diff, tolerance) {
        throw "Assertion failed: " + message + " (diff: " + abs_diff.to_string() + " > " + epsilon.to_string() + ")";
    }
}
