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
    // Prefer the represented values themselves while both compensated
    // components and their total remain finite. Normalizing preemptively
    // can erase a small residual even when large terms cancel exactly.
    let sum = 0.0;
    let correction = 0.0;
    let overflowed = false;
    let max_finite = 1.7976931348623157e308;
    for x in arr {
        let value = x * 1.0;
        let next = sum + value;
        if math_exact_gt(next,max_finite) || math_exact_gt(-next,max_finite) {
            overflowed = true;
            break;
        }
        correction += if sum.abs() >= value.abs() {
            (sum-next)+value
        } else { (value-next)+sum };
        sum = next;
        if math_exact_gt(correction,max_finite) || math_exact_gt(-correction,max_finite) {
            overflowed = true;
            break;
        }
    }
    let total = sum + correction;
    if !overflowed && !math_exact_gt(total,max_finite) && !math_exact_gt(-total,max_finite) {
        return total / n;
    }

    // A finite sum may cross the representable range only because like
    // signs arrived first. Retry in a sign-balanced order before dividing
    // by the maximum magnitude, which could discard a tiny residual.
    let positives = [];
    let negatives = [];
    let all_finite = true;
    for x in arr {
        let value = x * 1.0;
        if value != value || math_exact_gt(value.abs(),max_finite) {
            all_finite = false;
            break;
        }
        if math_exact_gt(0.0,value) { negatives.push(value); }
        else { positives.push(value); }
    }
    if all_finite {
        let pi = 0;
        let ni = 0;
        sum = 0.0;
        correction = 0.0;
        overflowed = false;
        for unused in 0..arr.len() {
            let value = 0.0;
            if ni < negatives.len() && (pi >= positives.len() || math_exact_gt(sum,0.0)) {
                value = negatives[ni];
                ni += 1;
            } else {
                value = positives[pi];
                pi += 1;
            }
            let next = sum + value;
            if math_exact_gt(next,max_finite) || math_exact_gt(-next,max_finite) {
                overflowed = true;
                break;
            }
            correction += if sum.abs() >= value.abs() {
                (sum-next)+value
            } else { (value-next)+sum };
            sum = next;
            if math_exact_gt(correction,max_finite) || math_exact_gt(-correction,max_finite) {
                overflowed = true;
                break;
            }
        }
        total = sum + correction;
        if !overflowed && !math_exact_gt(total,max_finite) && !math_exact_gt(-total,max_finite) {
            return total / n;
        }
    }

    // A genuinely overflowing represented total still needs scaling.

    let normalized = 0.0;
    let normalized_correction = 0.0;
    for x in arr {
        let value = (x * 1.0) / scale;
        let next = normalized + value;
        normalized_correction += if normalized.abs() >= value.abs() {
            (normalized-next)+value
        } else { (value-next)+normalized };
        normalized = next;
    }
    return ((normalized + normalized_correction) / n) * scale;
}

// Center relative to the represented first abscissa, then normalize
// deviations before squaring. This preserves a finite standard deviation
// even when the corresponding variance is not representable.
fn scaled_dispersion(arr, denominator, squared) {
    let anchor = arr[0] * 1.0;
    let shifted = [];
    let input_scale = 0.0;
    let overflowed = false;
    for x in arr {
        let value = x * 1.0;
        let magnitude = if math_exact_gt(0.0,value) { -value } else { value };
        if value != value || math_exact_gt(magnitude,1.7976931348623157e308) {
            // Preserve the former nonfinite arithmetic behavior.
            let m = mean(arr);
            let ss = 0.0;
            for q in arr { let d = (q*1.0)-m; ss += d*d; }
            let v = ss/denominator;
            return if squared { v } else { v.sqrt() };
        }
        if math_exact_gt(magnitude,input_scale) { input_scale = magnitude; }
        let diff = value-anchor;
        let abs_diff = if math_exact_gt(0.0,diff) { -diff } else { diff };
        if math_exact_gt(abs_diff,1.7976931348623157e308) { overflowed = true; }
        shifted.push(diff);
    }
    let factor = 1.0;
    if overflowed {
        factor = input_scale;
        shifted = [];
        for x in arr { shifted.push((x * 1.0)/factor); }
    }
    // Scale subnormal residuals before centering, or the half-unit
    // mean rounds away before subtraction. Rescale only the result.
    if !overflowed {
        let residual_scale = 0.0;
        for value in shifted {
            if math_exact_gt(value.abs(),residual_scale) { residual_scale = value.abs(); }
        }
        let min_normal = 2.2250738585072014e-308;
        if math_exact_gt(residual_scale,0.0) && math_exact_gt(min_normal,residual_scale) {
            factor = min_normal;
            let normalized = [];
            for value in shifted { normalized.push(value/factor); }
            shifted = normalized;
        }
    }
    let center = mean(shifted);
    let residuals = [];
    let scale = 0.0;
    for x in shifted {
        let diff = x-center;
        residuals.push(diff);
        let magnitude = if math_exact_gt(0.0,diff) { -diff } else { diff };
        if math_exact_gt(magnitude,scale) { scale = magnitude; }
    }
    if !math_exact_gt(scale,0.0) { return 0.0; }
    let norm_sq = 0.0;
    for x in residuals {
        let z = x/scale;
        norm_sq += z*z;
    }
    let mean_sq = norm_sq/denominator;
    if squared && !overflowed && factor == 1.0 {
        return (mean_sq*scale)*scale;
    }
    let deviation = (mean_sq.sqrt()*scale)*factor;
    if squared { return deviation*deviation; }
    return deviation;
}

fn variance(arr) {
    if arr.len() < 2 { return 0.0; }
    return scaled_dispersion(arr,(arr.len()-1)*1.0,true);
}

fn stddev(arr) {
    if arr.len() < 2 { return 0.0; }
    return scaled_dispersion(arr,(arr.len()-1)*1.0,false);
}

fn population_variance(arr) {
    if arr.is_empty() { return 0.0; }
    return scaled_dispersion(arr,arr.len()*1.0,true);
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
    // Sum before division for subnormal ties; rounding only the small
    // difference before addition can pick the wrong even significand.
    // An overflowing signed sum of finite endpoints is the exceptional
    // case where halving each normal endpoint first is exact.
    let combined = m1 + m2;
    if math_exact_gt(combined,1.7976931348623157e308) ||
       math_exact_gt(-combined,1.7976931348623157e308) {
        return m1 / 2.0 + m2 / 2.0;
    }
    return combined / 2.0;
}

// Compute estimated quantile p in range [0.0, 1.0]
// A single sorted support can answer an entire quantile vector.
fn quantile_sorted(sorted, p) {
    if sorted.is_empty() {
        return 0.0;
    }
    if p <= 0.0 && !math_exact_gt(p,0.0) {
        return sorted[0] * 1.0;
    }
    if p >= 1.0 && !math_exact_gt(1.0,p) {
        return sorted[sorted.len() - 1] * 1.0;
    }
    let idx = p * ((sorted.len() - 1) * 1.0);
    let low = idx.to_int();
    let high = low + 1;
    let weight = idx - (low * 1.0);
    if high >= sorted.len() {
        return sorted[low] * 1.0;
    }
    let a = sorted[low] * 1.0;
    let b = sorted[high] * 1.0;
    // Reuse the one-rounding midpoint for exact half weights. The
    // difference-first formula rounds a subnormal half-increment too early.
    if !math_exact_gt(weight,0.5) && !math_exact_gt(0.5,weight) {
        return median([a,b]);
    }
    // Fuse a representable span with the endpoint so non-midpoint
    // subnormal interpolants round only once.
    let span = b-a;
    if !math_exact_gt(span,1.7976931348623157e308) &&
       !math_exact_gt(-span,1.7976931348623157e308) {
        let primary = math_fma(span,weight,a);
        // Recover the low part of b + (-a) with an error-free TwoSum.
        // Fusing the rounded span alone can still erase the true residual
        // when the weighted span cancels a large endpoint.
        let virtual = span-b;
        let error = (b-(span-virtual))+((-a)-virtual);
        if math_exact_gt(error,0.0) || math_exact_gt(0.0,error) {
            return math_fma(error,weight,primary);
        }
        return primary;
    }
    // Opposite-sign extreme endpoints may have an overflowing difference.
    return a * (1.0 - weight) + b * weight;
}

// Single-query behavior and all interpolation cases are unchanged.
fn quantile(arr, p) {
    let sorted = arr;
    sorted.sort();
    return quantile_sorted(sorted, p);
}

// Multiple requested quantiles share the same ordering, preserving request
// order and duplicates. Empty input follows the scalar zero convention.
fn quantiles(arr, probabilities) {
    let sorted = arr;
    sorted.sort();
    let result = [];
    for p in probabilities {
        result.push(quantile_sorted(sorted, p));
    }
    return result;
}

// Interquartile range (IQR = Q3 - Q1)
fn iqr(arr) {
    let sorted = arr;
    sorted.sort();
    return quantile_sorted(sorted, 0.75) - quantile_sorted(sorted, 0.25);
}

// Normalize represented scalar coordinates before computing shape moments.
// Translation and positive scaling preserve standardized moments, while an
// absolute rounded mean or unrepresentable standard deviation can corrupt them.
fn shape_sample(arr) {
    let anchor = arr[0] * 1.0;
    let shifted = [];
    let scale = 0.0;
    let input_scale = 0.0;
    let overflowed = false;
    let max_finite = 1.7976931348623157e308;
    for item in arr {
        let x = item * 1.0;
        if x != x || math_exact_gt(x.abs(),max_finite) { return arr; }
        if math_exact_gt(x.abs(),input_scale) { input_scale = x.abs(); }
        let d = x-anchor;
        if math_exact_gt(d.abs(),max_finite) { overflowed = true; }
        else if math_exact_gt(d.abs(),scale) { scale = d.abs(); }
        shifted.push(d);
    }
    let normalized = [];
    if overflowed {
        for item in arr { normalized.push((item*1.0)/input_scale); }
    } else if math_exact_gt(scale,0.0) {
        for d in shifted { normalized.push(d/scale); }
    } else {
        return shifted;
    }
    return normalized;
}

// Sample skewness (third standardized moment)
fn skewness(arr) {
    if arr.len() < 3 {
        return 0.0;
    }
    let sample = shape_sample(arr);
    let m = mean(sample);
    let s = stddev(sample);
    if s == 0.0 {
        return 0.0;
    }
    let n = arr.len() * 1.0;
    let sum_cube = 0.0;
    for x in sample {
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
    let sample = shape_sample(arr);
    let m = mean(sample);
    let s = stddev(sample);
    if s == 0.0 {
        return 0.0;
    }
    let n = arr.len() * 1.0;
    let sum_quad = 0.0;
    for x in sample {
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
