/*
 * High-precision Mathematical and Numerical Algorithms
 *
 * Implements clamps, linear interpolation, geometric distances, fast powers,
 * factorial, combinations, vector dot products, and matrix operations.
 */

// Constrain value between min and max bounds
fn clamp(val, min_val, max_val) {
    if val < min_val {
        return min_val;
    }
    if val > max_val {
        return max_val;
    }
    return val;
}

// Linear interpolation between two points
fn lerp(start, finish, t) {
    // Preserve the integer path and out-of-interval extrapolation semantics.
    if type_of(start) != "f64" && type_of(finish) != "f64" && type_of(t) != "f64" {
        return start + (finish-start)*t;
    }
    let a=start*1.0;
    let b=finish*1.0;
    let w=t*1.0;
    let max_finite=1.7976931348623157e308;
    if a!=a || b!=b || w!=w || math_exact_gt(a.abs(),max_finite) ||
       math_exact_gt(b.abs(),max_finite) || math_exact_gt(0.0,w) || math_exact_gt(w,1.0) {
        return start + (finish-start)*t;
    }
    // Endpoints and midpoint are evaluated before any potentially
    // overflowing difference or separately rounded subnormal increment.
    if !math_exact_gt(w,0.0) { return a; }
    if !math_exact_gt(1.0,w) { return b; }
    if !math_exact_gt(w,0.5) && !math_exact_gt(0.5,w) {
        let combined=a+b;
        if math_exact_gt(combined.abs(),max_finite) { return a/2.0+b/2.0; }
        return combined/2.0;
    }
    let span=b-a;
    if math_exact_gt(span.abs(),max_finite) {
        return a*(1.0-w)+b*w;
    }
    let primary=math_fma(span,w,a);
    let virtual=span-b;
    let low=(b-(span-virtual))+((-a)-virtual);
    return math_fma(low,w,primary);
}

// Absolute value for numeric types
fn abs(val) {
    if val < 0 {
        return -val;
    }
    return val;
}

// Compute greatest common divisor via Euclidean algorithm
fn gcd(a, b) {
    let x = a;
    let y = b;
    // The signed range contains one more negative value than positive.
    // Work in the nonpositive domain so the minimum integer never needs abs.
    if x > 0 { x = -x; }
    if y > 0 { y = -y; }
    while y != 0 {
        if y == -1 { return 1; }
        let temp = y;
        y = x % y;
        if y > 0 { y = -y; }
        x = temp;
    }
    let min_integer = -9223372036854775807 - 1;
    if x == min_integer { throw "GCD exceeds signed integer range"; }
    return -x;
}

// Compute least common multiple
fn lcm(a, b) {
    if a == 0 || b == 0 {
        return 0;
    }
    let d = gcd(a, b);
    // Cancel the common factor before multiplication: the minimal period
    // can fit the integer domain even when the unreduced product cannot.
    return abs((a / d) * b);
}

// Compute factorial of integer N
fn factorial(n) {
    if n <= 1 {
        return 1;
    }
    let acc = 1;
    for i in 2..=n {
        acc *= i;
    }
    return acc;
}

// Compute binomial combination nCr
fn combination(n, r) {
    if r < 0 || r > n {
        return 0;
    }
    if r == 0 || r == n {
        return 1;
    }
    let k = r;
    if k > n - k {
        k = n - k;
    }
    let c = 1;
    for i in 0..k {
        // Cancel each exact denominator factor before multiplying. The
        // previous coefficient and numerator contain it by the recurrence.
        let numerator = n - i;
        let denominator = i + 1;
        let factor = gcd(numerator, denominator);
        numerator /= factor;
        denominator /= factor;
        let remaining = gcd(c, denominator);
        c /= remaining;
        denominator /= remaining;
        if denominator != 1 { throw "Nonintegral binomial recurrence"; }
        c *= numerator;
    }
    return c;
}

// Fast integer exponentiation by squaring
fn pow_int(base, exp) {
    if exp < 0 {
        return 0;
    }
    let result = 1;
    let b = base;
    let e = exp;
    while e > 0 {
        if e % 2 == 1 {
            result *= b;
        }
        e /= 2;
        if e > 0 { b *= b; }
    }
    return result;
}

// Compute dot product of two numerical vectors
fn vector_dot(v1, v2) {
    if v1.len() != v2.len() {
        return 0.0;
    }
    let sum = 0.0;
    let residual = 0.0;
    let ordinary = false;
    for i in 0..v1.len() {
        // Keep the existing represented product (including integer semantics),
        // and compensate the subsequent finite floating-point accumulation.
        let term = (v1[i] * v2[i]) * 1.0;
        let next = sum + term;
        if ordinary || !math_is_finite(term) || !math_is_finite(next) {
            ordinary = true;
            residual = 0.0;
        } else {
            if math_exact_gt(term.abs(), sum.abs()) {
                residual += (term - next) + sum;
            } else {
                residual += (sum - next) + term;
            }
            if !math_is_finite(residual) {
                ordinary = true;
                residual = 0.0;
            }
        }
        sum = next;
    }
    return sum + residual;
}

// Scale first so squaring representable components does not overflow
// or underflow before computing their Euclidean norm.
fn vector_scale(v) {
    let scale = 0.0;
    for x in v {
        let value = x * 1.0;
        let magnitude = if math_exact_gt(0.0, value) { -value } else { value };
        if math_exact_gt(magnitude, scale) { scale = magnitude; }
    }
    return scale;
}

fn vector_scaled_norm(v, scale) {
    let sum_sq = 0.0;
    for x in v {
        let q = (x * 1.0) / scale;
        sum_sq += q * q;
    }
    return sum_sq.sqrt();
}

fn vector_magnitude(v) {
    let scale = vector_scale(v);
    if !math_exact_gt(scale, 0.0) { return 0.0; }
    return scale * vector_scaled_norm(v, scale);
}

// Normalize via the scaled coordinates even when the absolute norm overflows.
fn vector_normalize(v) {
    let scale = vector_scale(v);
    if !math_exact_gt(scale, 0.0) { return v; }
    let mag = vector_scaled_norm(v, scale);
    let out = [];
    for x in v {
        out.push(((x * 1.0) / scale) / mag);
    }
    return out;
}

// 2x2 Matrix multiplication
fn matrix_mul_2x2(m1, m2) {
    let a00 = m1[0][0] * m2[0][0] + m1[0][1] * m2[1][0];
    let a01 = m1[0][0] * m2[0][1] + m1[0][1] * m2[1][1];
    let a10 = m1[1][0] * m2[0][0] + m1[1][1] * m2[1][0];
    let a11 = m1[1][0] * m2[0][1] + m1[1][1] * m2[1][1];
    return [[a00, a01], [a10, a11]];
}

// Determinant of 2x2 matrix
fn matrix_det_2x2(m) {
    return m[0][0] * m[1][1] - m[0][1] * m[1][0];
}

// For a single abstract odd-part multiplicity, count binary carries without
// expanding a list. The count, not the part's value, determines compression.
fn partition_carry_profile(count) {
    if (type_of(count) != "i64" && type_of(count) != "i32") || count < 0 {
        throw "Expected nonnegative integer multiplicity";
    }
    let kept = 0;
    let remaining = count;
    let carry_steps = [];
    while remaining > 0 {
        kept += remaining % 2;
        remaining /= 2;
        if remaining > 0 { carry_steps.push(remaining); }
    }
    return #{ retained: kept, merged: count - kept, carries: carry_steps };
}
