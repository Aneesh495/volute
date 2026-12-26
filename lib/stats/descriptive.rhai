/*
 * Descriptive Statistics and Distribution Metrics
 *
 * Implements sample moments, quantiles, dispersion, and shape parameters.
 */

// Compute arithmetic mean of numerical array
fn mean(arr) {
    if arr.is_empty() {
        return 0.0;
    }
    let scale = 0.0;
    for x in arr {
        let magnitude = (x * 1.0).abs();
        if magnitude > scale {
            scale = magnitude;
        }
    }
    let n = arr.len() * 1.0;
    // Test finite magnitudes before summing: the runtime's comparison of
    // an already-overflowed total is not suitable for selecting the fallback.
    if scale > 1.0e308 / n {
        let normalized = 0.0;
        for x in arr {
            normalized += (x * 1.0) / scale;
        }
        return (normalized / n) * scale;
    }
    let sum = 0.0;
    for x in arr {
        sum += x * 1.0;
    }
    return sum / n;
}

// Compute sample variance using two-pass algorithm for numerical stability
fn variance(arr) {
    if arr.len() < 2 {
        return 0.0;
    }
    let m = mean(arr);
    let sum_sq = 0.0;
    for x in arr {
        let diff = (x * 1.0) - m;
        sum_sq += diff * diff;
    }
    return sum_sq / ((arr.len() - 1) * 1.0);
}

// Compute sample standard deviation
fn stddev(arr) {
    return variance(arr).sqrt();
}

// Compute population variance
fn population_variance(arr) {
    if arr.is_empty() {
        return 0.0;
    }
    let m = mean(arr);
    let sum_sq = 0.0;
    for x in arr {
        let diff = (x * 1.0) - m;
        sum_sq += diff * diff;
    }
    return sum_sq / (arr.len() * 1.0);
}

// Compute median using simple selection
fn median(arr) {
    if arr.is_empty() {
        return 0.0;
    }
    let sorted = arr;
    sorted.sort();
    let n = sorted.len();
    if n % 2 == 1 {
        return sorted[n / 2] * 1.0;
    }
    let m1 = sorted[(n / 2) - 1] * 1.0;
    let m2 = sorted[n / 2] * 1.0;
    // Same-sign endpoints can overflow when added, even when the midpoint fits.
    if (m1 >= 0.0 && m2 >= 0.0) || (m1 <= 0.0 && m2 <= 0.0) {
        return m1 + (m2 - m1) / 2.0;
    }
    return (m1 + m2) / 2.0;
}

// Compute estimated quantile p in range [0.0, 1.0]
fn quantile(arr, p) {
    if arr.is_empty() {
        return 0.0;
    }
    if p <= 0.0 {
        let sorted = arr;
        sorted.sort();
        return sorted[0] * 1.0;
    }
    if p >= 1.0 {
        let sorted = arr;
        sorted.sort();
        return sorted[sorted.len() - 1] * 1.0;
    }
    let sorted = arr;
    sorted.sort();
    let idx = p * ((sorted.len() - 1) * 1.0);
    let low = idx.to_int();
    let high = low + 1;
    let weight = idx - (low * 1.0);
    if high >= sorted.len() {
        return sorted[low] * 1.0;
    }
    let a = sorted[low] * 1.0;
    let b = sorted[high] * 1.0;
    // Same-sign endpoints admit a finite difference; preserve equal tiny
    // endpoints instead of separately rounding two subnormal products.
    if (a >= 0.0 && b >= 0.0) || (a <= 0.0 && b <= 0.0) {
        return a + (b - a) * weight;
    }
    // Opposite-sign endpoints may have an overflowing difference.
    return a * (1.0 - weight) + b * weight;
}

// Interquartile range (IQR = Q3 - Q1)
fn iqr(arr) {
    let q1 = quantile(arr, 0.25);
    let q3 = quantile(arr, 0.75);
    return q3 - q1;
}

// Sample skewness (third standardized moment)
fn skewness(arr) {
    if arr.len() < 3 {
        return 0.0;
    }
    let m = mean(arr);
    let s = stddev(arr);
    if s == 0.0 {
        return 0.0;
    }
    let n = arr.len() * 1.0;
    let sum_cube = 0.0;
    for x in arr {
        let z = ((x * 1.0) - m) / s;
        sum_cube += z * z * z;
    }
    let factor = (n / ((n - 1.0) * (n - 2.0)));
    return factor * sum_cube;
}

// Sample excess kurtosis (fourth standardized moment - 3)
fn excess_kurtosis(arr) {
    if arr.len() < 4 {
        return 0.0;
    }
    let m = mean(arr);
    let s = stddev(arr);
    if s == 0.0 {
        return 0.0;
    }
    let n = arr.len() * 1.0;
    let sum_quad = 0.0;
    for x in arr {
        let z = ((x * 1.0) - m) / s;
        sum_quad += z * z * z * z;
    }
    let term1 = (n * (n + 1.0)) / ((n - 1.0) * (n - 2.0) * (n - 3.0));
    let term2 = (3.0 * (n - 1.0) * (n - 1.0)) / ((n - 2.0) * (n - 3.0));
    return (term1 * sum_quad) - term2;
}


// Given two bounded histograms on the same consecutive integer alphabet,
// find the order of vanishing at z=1 of their difference polynomial.
// A nonzero difference with root multiplicity r has equal raw moments
// of orders 0..r-1 (including count). Identical histograms are separate.
fn histogram_moment_order(left, right) {
    if left.len() != right.len() || left.is_empty() || left.len() > 7 {
        throw "expected equal histogram widths in 1..7";
    }
    let coefficients = [];
    let total_left = 0;
    let total_right = 0;
    for i in 0..left.len() {
        if type_of(left[i]) != "i64" || type_of(right[i]) != "i64" ||
            left[i] < 0 || right[i] < 0 || left[i] > 7 || right[i] > 7 {
            throw "expected bounded integer histogram counts";
        }
        total_left += left[i];
        total_right += right[i];
        coefficients.push(left[i] - right[i]);
    }
    if total_left > 7 || total_right > 7 {
        throw "histogram mass exceeds study bounds";
    }
    let identical = true;
    for x in coefficients { if x != 0 { identical = false; } }
    if identical { return #{ identical: true, order: 0 }; }

    let order = 0;
    while coefficients.len() > 0 {
        let at_one = 0;
        for c in coefficients { at_one += c; }
        if at_one != 0 { return #{ identical: false, order: order }; }
        let quotient = [];
        let running = 0;
        // For ascending coefficients, q[j] = -sum(c[0..j]).
        for j in 0..(coefficients.len() - 1) {
            running += coefficients[j];
            quotient.push(-running);
        }
        coefficients = quotient;
        order += 1;
    }
    throw "nonzero polynomial unexpectedly vanished";
}


// Exact bounded diagnostic for equal-length integer samples. Matching all
// lower power sums leaves only the monic polynomial's constant unresolved.
// Return the actual constant difference and omitted-moment prediction;
// a mismatching lower prefix must not be treated as such a certificate.
fn root_moment_constant_delta(left, right) {
    let n = left.len();
    if n != right.len() || n < 1 || n > 8 {
        throw "expected equal sample lengths in 1..8";
    }
    for x in left + right {
        if type_of(x) != "i64" || x < -16 || x > 16 {
            throw "expected bounded signed integer roots";
        }
    }
    let first_difference = 0;
    let final_delta = 0;
    for k in 1..(n+1) {
        let delta = 0;
        for i in 0..n {
            let a = 1;
            let b = 1;
            for j in 0..k { a *= left[i]; b *= right[i]; }
            delta += b-a;
        }
        if delta != 0 && first_difference == 0 { first_difference = k; }
        if k == n { final_delta = delta; }
    }
    let left_constant = 1;
    let right_constant = 1;
    for i in 0..n {
        left_constant *= -left[i];
        right_constant *= -right[i];
    }
    let constant_delta = right_constant-left_constant;
    let lower_equal = first_difference == 0 || first_difference == n;
    if lower_equal && final_delta != -n * constant_delta {
        throw "omitted Newton identity mismatch";
    }
    return #{ lower_equal: lower_equal, first_difference: first_difference,
        constant_delta: constant_delta, omitted_power_sum_delta: final_delta,
        implied_delta: if lower_equal { -n * constant_delta } else { () } };
}
