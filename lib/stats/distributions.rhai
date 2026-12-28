/*
 * Statistical Probability Distributions and Error Functions
 *
 * Implements Gaussian Normal PDF, CDF (via Chebyshev/Abramowitz polynomial),
 * and Exponential distributions.
 */

const PI = 3.141592653589793;

// Standardize without overflowing a difference between finite endpoints.
fn standardized(x, mean_val, stddev_val) {
    let a = x * 1.0;
    let b = mean_val * 1.0;
    let sigma = stddev_val * 1.0;
    let diff = a - b;
    if math_is_finite(a) && math_is_finite(b) && !math_is_finite(diff) {
        return a / sigma - b / sigma;
    }
    return diff / sigma;
}

// Normal distribution Probability Density Function (PDF)
fn normal_pdf(x, mean_val, stddev_val) {
    let sigma = stddev_val * 1.0;
    // NaN is unordered: preserve its propagation, not a point mass.
    if !math_is_finite(sigma) && !math_exact_gt(sigma, 0.0) && !math_exact_gt(0.0, sigma) {
        return sigma;
    }
    if !math_exact_gt(sigma, 0.0) {
        return 0.0;
    }
    let z = standardized(x, mean_val, sigma);
    // Scale the density in log-space once: the denominator may overflow
    // while the final (possibly subnormal) density remains representable.
    let exponent = -0.5 * z * z - ln(sigma) - 0.9189385332046727;
    return exponent.exp();
}

// Error function erf(x) approximation via Abramowitz and Stegun 7.1.26
fn erf_approx(x) {
    let sign = if x < 0.0 { -1.0 } else { 1.0 };
    let abs_x = if x < 0.0 { -x * 1.0 } else { x * 1.0 };

    let p = 0.3275911;
    let a1 = 0.254829592;
    let a2 = -0.284496736;
    let a3 = 1.421413741;
    let a4 = -1.453152027;
    let a5 = 1.061405429;

    let t = 1.0 / (1.0 + p * abs_x);
    let poly = t * (a1 + t * (a2 + t * (a3 + t * (a4 + t * a5))));
    let val = 1.0 - poly * (-abs_x * abs_x).exp();

    return sign * val;
}

// Direct smaller Gaussian tail, using the central integral's convergent
// series and a Mills-ratio continued fraction away from the centre.
// In particular, never subtract an erf rounded to -1 to obtain a lower tail.
fn normal_small_tail(z) {
    if math_exact_gt(3.0, z) {
        let term = z;
        let total = z;
        for k in 1..81 {
            term *= (-z*z/2.0) / (k*1.0);
            total += term / (2.0*(k*1.0)+1.0);
        }
        return 0.5 - total / 2.5066282746310002;
    }
    let denom = z;
    for j in 0..128 {
        let k = 128 - j;
        denom = z + (k*1.0) / denom;
    }
    return (-0.5*z*z - ln(denom) - 0.9189385332046727).exp();
}

// Normal Cumulative Distribution Function (CDF)
fn normal_cdf(x, mean_val, stddev_val) {
    let sigma = stddev_val * 1.0;
    // NaN is unordered: preserve its propagation, not a point mass.
    if !math_is_finite(sigma) && !math_exact_gt(sigma, 0.0) && !math_exact_gt(0.0, sigma) {
        return sigma;
    }
    if !math_exact_gt(sigma, 0.0) {
        return if math_exact_gt(mean_val*1.0, x*1.0) { 0.0 } else { 1.0 };
    }
    let z = standardized(x, mean_val, sigma);
    if !math_is_finite(z) {
        if math_exact_gt(z, 0.0) { return 1.0; }
        if math_exact_gt(0.0, z) { return 0.0; }
        return z;
    }
    let tail = normal_small_tail(z.abs());
    return if math_exact_gt(0.0, z) { tail } else { 1.0-tail };
}
