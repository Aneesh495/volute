import "lib/stats/descriptive" as descriptive;

/*
 * Ordinary Least Squares (OLS) Linear Regression
 *
 * Implements linear slope, intercept, correlation coefficient, and predictions.
 */

// Center in represented residual coordinates before normalizing. Scaling
// avoids overflow and underflow in products of finite scalar samples.
fn regression_coordinates(values) {
    let anchor = values[0]*1.0;
    let raw_scale = 0.0;
    let scale = 0.0;
    let shifted = [];
    let overflowed = false;
    for value in values {
        let x = value*1.0;
        if math_exact_gt(x.abs(),raw_scale) { raw_scale = x.abs(); }
        let difference = x-anchor;
        if math_exact_gt(difference.abs(),1.7976931348623157e308) {
            overflowed = true;
        } else if math_exact_gt(difference.abs(),scale) {
            scale = difference.abs();
        }
        shifted.push(difference);
    }
    let normalized = [];
    if overflowed {
        for value in values { normalized.push((value*1.0)/raw_scale); }
        return #{values:normalized,scale:raw_scale};
    }
    if !math_exact_gt(scale,0.0) { return #{values:shifted,scale:0.0}; }
    for difference in shifted { normalized.push(difference/scale); }
    return #{values:normalized,scale:scale};
}

// Fit simple linear regression y = slope * x + intercept
fn fit_linear_regression(xs, ys) {
    if xs.len() != ys.len() || xs.len() < 2 {
        return #{
            slope: 0.0,
            intercept: 0.0,
            r_squared: 0.0,
            is_valid: false
        };
    }

    let a = regression_coordinates(xs);
    let b = regression_coordinates(ys);
    let mean_x = descriptive::mean(a.values);
    let mean_y = descriptive::mean(b.values);
    let xx = 0.0;
    let yy = 0.0;
    let cross = 0.0;
    for i in 0..xs.len() {
        let x = a.values[i] - mean_x;
        let y = b.values[i] - mean_y;
        xx += x*x;
        yy += y*y;
        cross += x*y;
    }

    if !math_exact_gt(xx,0.0) {
        return #{
            slope: 0.0,
            intercept: descriptive::mean(ys),
            r_squared: 0.0,
            is_valid: false
        };
    }

    let normalized_slope = cross/xx;
    let slope = 0.0;
    if math_exact_gt(b.scale,0.0) {
        if math_is_finite(normalized_slope) &&
           !math_exact_gt(normalized_slope,0.0) &&
           !math_exact_gt(0.0,normalized_slope) {
            // A zero fitted slope stays zero at any finite sample scale.
            slope = 0.0;
        } else {
            let ratio = b.scale/a.scale;
            if !math_is_finite(ratio) || !math_exact_gt(ratio,0.0) {
                // Multiplying the normalized slope first can preserve a
                // representable slope when the scale ratio alone cannot.
                slope = (normalized_slope*b.scale)/a.scale;
            } else {
                slope = normalized_slope*ratio;
            }
        }
    }
    let intercept = math_fma(-slope, descriptive::mean(xs), descriptive::mean(ys));
    let residual = 0.0;
    for i in 0..xs.len() {
        let difference = (b.values[i]-mean_y) -
            normalized_slope*(a.values[i]-mean_x);
        residual += difference*difference;
    }
    let r_sq = if !math_exact_gt(yy,0.0) { 1.0 } else { 1.0-residual/yy };
    return #{
        slope: slope,
        intercept: intercept,
        r_squared: r_sq,
        is_valid: true
    };
}

// Predict Y for given X using linear model
fn predict(model, x) {
    if !model.is_valid {
        return 0.0;
    }
    return math_fma(model.slope, x * 1.0, model.intercept);
}

// Compute Pearson correlation coefficient
fn pearson_correlation(xs, ys) {
    if xs.len() != ys.len() || xs.len() < 2 {
        return 0.0;
    }
    // Translate/scale before forming products to preserve represented
    // variation and avoid raw second-moment cancellation.
    let a = descriptive::shape_sample(xs);
    let b = descriptive::shape_sample(ys);
    let ma = descriptive::mean(a);
    let mb = descriptive::mean(b);
    let cross = 0.0;
    let xx = 0.0;
    let yy = 0.0;
    for i in 0..xs.len() {
        let x = a[i] * 1.0 - ma;
        let y = b[i] * 1.0 - mb;
        cross += x*y;
        xx += x*x;
        yy += y*y;
    }
    if !math_exact_gt(xx,0.0) || !math_exact_gt(yy,0.0) {
        return 0.0;
    }
    let result = cross / (xx.sqrt() * yy.sqrt());
    if math_exact_gt(result,1.0) { return 1.0; }
    if math_exact_gt(-1.0,result) { return -1.0; }
    return result;
}
