import "lib/stats/descriptive" as d;
import "lib/stats/streaming" as s;
import "lib/stats/outliers" as o;
import "lib/stats/regression" as r;
import "lib/testing/assert" as test;
import "lib/stats/distributions" as dist;

// 1. Descriptive
let data = [10, 20, 30, 40, 50];
test::assert_near(d::mean(data), 30.0, 0.001, "mean check");
test::assert_near(d::variance(data), 250.0, 0.001, "variance check");
test::assert_near(d::median(data), 30.0, 0.001, "median check");

test::assert(d::median([1.0e308, 1.0e308]) == 1.0e308, "large positive median stays finite");
test::assert(d::median([-1.0e308, -1.0e308]) == -1.0e308, "large negative median stays finite");
test::assert(d::median([-1.0e308, 1.0e308]) == 0.0, "opposite signs stay finite");
test::assert_near(d::median([2.0, 4.0]), 3.0, 0.001, "ordinary even median");

test::assert(d::mean([1.0e308, 1.0e308]) == 1.0e308, "positive mean avoids overflow");
test::assert(d::mean([-1.0e308, -1.0e308]) == -1.0e308, "negative mean avoids overflow");
test::assert(d::mean([1.0e308, 1.0e308, -1.0e308, -1.0e308]) == 0.0, "cancelled mean avoids intermediate overflow");
test::assert_near(d::mean([1.0e308, 1.0e308, -1.0e308]) / 1.0e308, 1.0 / 3.0, 1.0e-14, "unequal signed mean");
test::assert(d::mean([5.0e-324, 5.0e-324]) == 5.0e-324, "subnormal mean does not underflow");

// 2. Streaming Welford
let w = s::new_welford();
for x in data {
    w = s::update_welford(w, x);
}
test::assert_eq(w.count, 5, "welford count");
test::assert_near(w.mean, 30.0, 0.001, "welford mean");
test::assert_near(s::get_variance(w), 250.0, 0.001, "welford variance");

// 3. EWMA
let ewma = s::new_ewma(0.5);
ewma = s::update_ewma(ewma, 100.0);
ewma = s::update_ewma(ewma, 200.0);
test::assert_near(ewma.value, 150.0, 0.001, "ewma update");

// 4. Outliers
let z = o::z_score(60.0, 30.0, 15.811);
test::assert_near(z, 1.897, 0.01, "z score check");
test::assert(!o::is_z_outlier(60.0, 30.0, 15.811, 3.0), "z outlier false");
test::assert(o::is_z_outlier(100.0, 30.0, 15.811, 3.0), "z outlier true");

// 5. Linear Regression
let xs = [1.0, 2.0, 3.0, 4.0, 5.0];
let ys = [2.0, 4.0, 6.0, 8.0, 10.0];
let model = r::fit_linear_regression(xs, ys);
test::assert(model.is_valid, "model validity");
test::assert_near(model.slope, 2.0, 0.001, "regression slope");
test::assert_near(model.intercept, 0.0, 0.001, "regression intercept");
test::assert_near(model.r_squared, 1.0, 0.001, "perfect r-squared");
test::assert_near(r::predict(model, 10.0), 20.0, 0.001, "prediction check");


// Moment-equivalent histogram witnesses over the consecutive alphabet
// [-3,-2,-1,0,1,2,3]. The shift leaves the order of equality unchanged.
let moment_a = [2,0,0,2,0,0,0];
let moment_b = [1,2,0,0,1,0,0];
let w2 = d::histogram_moment_order(moment_a, moment_b);
test::assert(!w2.identical && w2.order == 3, "two equal moments, third differs");
let moment_c = [1,0,2,2,0,1,0];
let moment_d = [0,3,0,0,3,0,0];
let w3 = d::histogram_moment_order(moment_c, moment_d);
test::assert(!w3.identical && w3.order == 4, "three equal moments, fourth differs");
test::assert(d::histogram_moment_order(moment_a,moment_a).identical, "identical histograms");
test::assert_eq(d::histogram_moment_order([1,0],[0,0]).order, 0, "mass mismatch");
for mask in 0..16 {
    let a = [];
    let b = [];
    for i in 0..4 {
        a.push((mask >> i) & 1);
        b.push(((15-mask) >> i) & 1);
    }
    let expected = -1;
    for k in 0..4 {
        let difference = 0;
        for j in 0..4 {
            let power = 1;
            for power_index in 0..k { power *= j; }
            difference += (a[j]-b[j])*power;
        }
        if difference != 0 && expected < 0 { expected = k; }
    }
    let found = d::histogram_moment_order(a,b);
    test::assert(!found.identical && found.order == expected, "direct moment oracle");
}

// Exact constant and symmetric quantile controls across finite binary64 scales.
for p in [0.125, 0.25, 0.5, 0.75, 0.875] {
    test::assert(d::quantile([5.0e-324, 5.0e-324], p) == 5.0e-324, "constant subnormal quantile");
    test::assert(d::quantile([-5.0e-324, -5.0e-324], p) == -5.0e-324, "negative constant subnormal quantile");
    test::assert(d::quantile([1.0e308, 1.0e308], p) == 1.0e308, "constant huge quantile");
    test::assert_near(d::quantile([2.0, 10.0], p), 2.0 + 8.0*p, 1.0e-14, "ordinary affine quantile");
    test::assert_near(d::quantile([-1.0e308, 1.0e308], p) / 1.0e308, 2.0*p-1.0, 1.0e-14, "opposite sign quantile");
}


let root_a = [-9,-5,-1,7,8];
let root_b = [-8,-7,1,5,9];
let unresolved = d::root_moment_constant_delta(root_a,root_b);
test::assert(unresolved.lower_equal && unresolved.first_difference == 5, "five-root fifth moment discriminator");
test::assert_eq(unresolved.constant_delta,-5040,"constant difference");
test::assert_eq(unresolved.omitted_power_sum_delta,25200,"fifth sum difference");
test::assert_eq(unresolved.implied_delta,25200,"omitted Newton identity");
let same_roots = d::root_moment_constant_delta(root_a,[8,7,-1,-5,-9]);
test::assert(same_roots.lower_equal && same_roots.first_difference == 0 && same_roots.constant_delta == 0,
    "root order irrelevant");
for x in -5..6 {
    for y in -5..6 {
        // [x,y] and [x+1,y-1] have equal first moments. Their
        // constant products and squared sums differ by exact algebra.
        let result = d::root_moment_constant_delta([x,y],[x+1,y-1]);
        let expected = (x+1)*(y-1)-x*y;
        test::assert(result.lower_equal && result.constant_delta == expected, "constant delta control");
        test::assert_eq(result.omitted_power_sum_delta,-2*expected,"squared sum control");
    }
}
let mismatch = d::root_moment_constant_delta([1,2],[1,3]);
test::assert(!mismatch.lower_equal && mismatch.first_difference == 1, "prefix mismatch not a certificate");


// Finite scalar sample and population dispersion can survive unrepresentable
// raw squares. Ratios make the assertions robust against near-zero comparison.
for scale in [1.0e200,1.0e-200,1.0e308] {
    let ratio = d::stddev([-scale,scale])/scale;
    test::assert(math_exact_gt(ratio,1.414213562372) && math_exact_gt(1.414213562374,ratio), "finite scaled deviation exact bounds");
}
let sample_ratio=d::variance([-1.0e154,0.0,1.0e154])/1.0e308;
test::assert(math_exact_gt(sample_ratio,0.999999999999) && math_exact_gt(1.000000000001,sample_ratio), "finite sample variance exact bounds");
let pop_ratio=d::population_variance([-1.0e154,1.0e154])/1.0e308;
test::assert(math_exact_gt(pop_ratio,0.999999999999) && math_exact_gt(1.000000000001,pop_ratio), "finite population variance exact bounds");
test::assert_near(d::variance([1.0e12,1.0e12+1.0,1.0e12+2.0]),1.0,1.0e-12,"translated variance");


// Adjacent subnormal values have exact midpoint ties. Compare the
// dimensionless ratios using the exact comparator, not approximate equality.
let unit=5.0e-324;
for triple in [[1.0,2.0,2.0],[2.0,3.0,2.0],[-3.0,-2.0,-2.0],[-2.0,-1.0,-2.0]] {
    let got=d::median([triple[0]*unit,triple[1]*unit])/unit;
    test::assert(math_exact_gt(got,triple[2]-0.25) && math_exact_gt(triple[2]+0.25,got),
        "subnormal median rounds adjacent ties once");
}
test::assert(!math_exact_gt(d::median([1.0e308,1.0e308]),1.0e308),"large finite midpoint control");

for pair in [[1.0,2.0,2.0],[2.0,3.0,2.0],[-3.0,-2.0,-2.0],[-2.0,-1.0,-2.0],[1.0,1.0,1.0]] {
    let value=d::quantile([pair[0]*unit,pair[1]*unit],0.5)/unit;
    test::assert(math_exact_gt(value,pair[2]-0.25) && math_exact_gt(pair[2]+0.25,value),
        "subnormal quantile preserves adjacent midpoint ties");
}
test::assert(d::quantile([1.0e308,1.0e308],0.5)==1.0e308,"large quantile midpoint control");
test::assert_near(d::quantile([1.0,5.0],0.25),2.0,1.0e-12,"ordinary quarter quantile");

for magnitude in [1.0e16, 1.0e100, 1.0e308] {
    for residual in [1.0,-1.0] {
        let value=d::mean([magnitude,residual,-magnitude]);
        test::assert_near(value,residual/3.0,1.0e-12,"compensated signed residual mean");
        let reversed=d::mean([-magnitude,residual,magnitude]);
        test::assert_near(reversed,residual/3.0,1.0e-12,"reversed signed residual mean");
    }
}
test::assert_near(d::mean([1.0,2.0,3.0]),2.0,1.0e-12,"ordinary mean");


// Non-midpoint quarter-point exact integer-unit ties, measured in
// dimensionless units to avoid Rhai's approximate tiny equality.
for row in [[1.0,3.0,0.25,2.0],[-3.0,-1.0,0.75,-2.0],
            [1.0,5.0,0.25,2.0],[-1.0,1.0,0.25,0.0],
            [1.0,2.0,0.75,2.0]] {
    let actual=d::quantile([row[0]*unit,row[1]*unit],row[2])/unit;
    test::assert(math_exact_gt(actual,row[3]-0.25)&&math_exact_gt(row[3]+0.25,actual),
        "fused non-midpoint subnormal quantile");
}


// A finite raw compensated total must not be normalized just because
// intermediate input magnitudes are large. The scaled residual underflows.
for residual in [1.0e-300,-1.0e-300] {
    let got = d::mean([1.0e308,-1.0e308,residual]);
    let ratio = got/residual;
    test::assert(math_exact_gt(ratio,0.333333333332) && math_exact_gt(0.333333333335,ratio),
        "large cancelling values preserve tiny finite mean");
    let reordered = d::mean([residual,1.0e308,-1.0e308])/residual;
    test::assert(math_exact_gt(reordered,0.333333333332) && math_exact_gt(0.333333333335,reordered),
        "compensated finite cancellation preserves tiny initial residual");
}

let base_shape=[0.0,2.0,2.0,4.0,4.0,4.0];
let offset_shape=[1e16,1e16+2.0,1e16+2.0,1e16+4.0,1e16+4.0,1e16+4.0];
let tiny_shape=[0.0,2e-300,2e-300,4e-300,4e-300,4e-300];
let expected_skew=d::skewness(base_shape);
let expected_kurt=d::excess_kurtosis(base_shape);
for sample in [offset_shape,tiny_shape] {
    test::assert_near(d::skewness(sample),expected_skew,1e-10,"shape skew is translation and scale invariant");
    test::assert_near(d::excess_kurtosis(sample),expected_kurt,1e-10,"shape kurtosis is translation and scale invariant");
}
test::assert_near(d::excess_kurtosis([-1e308,0.0,0.0,1e308]),
    d::excess_kurtosis([-1.0,0.0,0.0,1.0]),1e-10,"shape kurtosis avoids overflowing span");


// Pearson correlation should not depend on the units or represented offset.
for scale in [1.0, 1.0e-200, 1.0e150] {
    let xv = [0.0, 1.0*scale, 2.0*scale, 3.0*scale];
    let yv = [0.0, 2.0*scale, 4.0*scale, 6.0*scale];
    let neg = [6.0*scale,4.0*scale,2.0*scale,0.0];
    test::assert_near(r::pearson_correlation(xv,yv),1.0,1.0e-12,"scaled positive Pearson");
    test::assert_near(r::pearson_correlation(xv,neg),-1.0,1.0e-12,"scaled negative Pearson");
}
let offset_x = [1.0e16,1.0e16+2.0,1.0e16+4.0,1.0e16+6.0];
test::assert_near(r::pearson_correlation(offset_x,[0,1,2,3]),1.0,1.0e-12,"offset Pearson");
test::assert_near(r::pearson_correlation([1,1,1],[1,2,3]),0.0,1.0e-12,"constant Pearson");


// Centered regression must preserve represented variation before squaring.
for scale in [1.0,1.0e-200,1.0e150] {
    let fit = r::fit_linear_regression([0.0,scale,2.0*scale,3.0*scale],
                                      [0.0,2.0*scale,4.0*scale,6.0*scale]);
    test::assert(fit.is_valid,"nonconstant scaled OLS");
    test::assert_near(fit.slope,2.0,1.0e-12,"scaled slope");
    test::assert_near(fit.r_squared,1.0,1.0e-12,"scaled fit quality");
}
let translated = r::fit_linear_regression([1.0e16,1.0e16+2.0,1.0e16+4.0,1.0e16+6.0],
                                         [0.0,1.0,2.0,3.0]);
test::assert(translated.is_valid,"translated nonconstant OLS");
test::assert_near(translated.slope,0.5,1.0e-12,"translated slope");
test::assert_near(translated.r_squared,1.0,1.0e-12,"translated fit quality");
let constant = r::fit_linear_regression([1,2,3],[7,7,7]);
test::assert(constant.is_valid,"constant response OLS");
test::assert_near(constant.slope,0.0,1.0e-12,"constant response slope");
test::assert_near(constant.r_squared,1.0,1.0e-12,"constant response fit");
test::assert(!r::fit_linear_regression([1,1,1],[1,2,3]).is_valid,"constant predictor invalid");


// Differently scaled finite samples can have an exactly zero fitted
// slope, or a finite nonzero slope although their scale ratio overflows.
let zero_slope = r::fit_linear_regression([-1.0e-308,0.0,1.0e-308],
                                          [1.0e308,-1.0e308,1.0e308]);
test::assert(zero_slope.is_valid,"orthogonal finite samples");
test::assert_near(zero_slope.slope,0.0,0.0,"zero slope survives extreme scale ratio");
test::assert_near(zero_slope.intercept / 1.0e308,1.0/3.0,1.0e-14,"finite intercept");
test::assert_near(zero_slope.r_squared,0.0,1.0e-14,"orthogonal fit quality");
let lo = 1.0e300;
let hi = 1.00000001e300;
let small = r::fit_linear_regression([0.0,1.0e-10,2.0e-10],[lo,0.0,hi]);
let expected = (hi-lo)/(2.0e-10);
test::assert(small.is_valid,"finite slope despite overflowing scale ratio");
test::assert_near(small.slope/expected,1.0,1.0e-7,"endpoint regression slope oracle");

    
// Four samples with a single one-unit outlier have sample standard
// deviation exactly half that unit. Binary64 ties-to-even gives zero.
for row in [[0.0,0.0,0.0,1.0],[1.0,0.0,0.0,0.0],
            [1.0,1.0,1.0,0.0],[-1.0,-1.0,-1.0,0.0],
            [1.0,1.0,1.0,2.0]] {
    let sample=[];
    for v in row { sample.push(v*unit); }
    let measured=d::stddev(sample)/unit;
    test::assert(math_exact_gt(0.25,measured),"subnormal sample half-unit deviation rounds to zero");
}
let normal_control=d::stddev([0.0,0.0,0.0,2.0*unit])/unit;
test::assert(math_exact_gt(normal_control,0.75)&&math_exact_gt(1.25,normal_control),
    "subnormal sample full-unit deviation stays representable");
test::assert_near(d::stddev([0.0,0.0,0.0,2.0]),1.0,1.0e-12,"ordinary sample dispersion");

// Finite opposite-sign interpolation preserves the exact residual lost when
// rounding the endpoint span. Rhai's approximate comparisons also must not
// collapse strictly interior weights to zero or one.
let p_edge = 1.1102230246251565e-16;
let b_edge = 9007199254740992.0;
for row in [[-b_edge,1.0,1.0-p_edge,-p_edge],[-1.0,b_edge,p_edge,p_edge],
            [-b_edge,27021597764222980.0,0.25,1.0],
            [-27021597764222980.0,b_edge,0.75,-1.0]] {
    let value = d::quantile([row[0],row[1]],row[2]);
    test::assert(!math_exact_gt(value,row[3]) && !math_exact_gt(row[3],value),
        "finite quantile preserves exact cancellation residual");
}

// Overflowed same-sign prefixes need not imply a zero scaled residual.
// Every row has exactly cancelling large represented values plus an
// independently specified tiny residual, yielding a finite nonzero mean.
for residual in [1.0e-300,-1.0e-300,1.0e-200,-1.0e-200] {
    for row in [[1.0e308,1.0e308,-1.0e308,-1.0e308,residual],
                [-1.0e308,-1.0e308,1.0e308,1.0e308,residual],
                [1.0e308,residual,1.0e308,-1.0e308,-1.0e308]] {
        let fraction=d::mean(row)/residual;
        test::assert(math_exact_gt(fraction,0.199999999999) && math_exact_gt(0.200000000001,fraction),
            "overflowed prefix preserves finite signed residual mean");
    }
}
let tiny_mean=d::mean([1.0e308,1.0e308,-1.0e308,-1.0e308,4.0*unit])/unit;
test::assert(!math_exact_gt(tiny_mean,1.0)&&!math_exact_gt(1.0,tiny_mean),
    "overflowed prefix preserves subnormal rounded mean");

// Tail probabilities are positive even after erf rounds to -1.
for pair in [[-10.0, 7.61985302416047e-24], [-20.0, 2.75362411860623e-89], [-30.0, 4.906713927148187e-198]] {
    let actual = dist::normal_cdf(pair[0], 0.0, 1.0);
    test::assert_near(actual / pair[1], 1.0, 1e-10, "normal lower tail preserves relative mass");
}
test::assert(math_exact_gt(dist::normal_cdf(-38.0, 0.0, 1.0), 0.0), "representable subnormal normal tail");
test::assert_near(dist::normal_pdf(0.0, 0.0, 1.0e308) / 3.989422804014327e-309, 1.0, 1e-10, "finite extreme-scale density");
test::assert_near(dist::normal_cdf(1.7e308, -1.7e308, 1.7e308), 0.9772498680518208, 1e-10, "standardization avoids overflowing finite difference");

// IEEE unordered standard deviations must not become a zero density or a point mass.
let invalid_sigma = ln(-1.0);
for value in [dist::normal_pdf(0.0,0.0,invalid_sigma),dist::normal_cdf(0.0,0.0,invalid_sigma)] {
    test::assert(!math_is_finite(value) && !math_exact_gt(value,0.0) && !math_exact_gt(0.0,value),
        "NaN standard deviation propagates in normal distribution");
}
test::assert_near(dist::normal_pdf(0.0,0.0,0.0),0.0,0.0,"zero scale density policy");
test::assert_near(dist::normal_cdf(-1.0,0.0,0.0),0.0,0.0,"zero scale lower policy");
test::assert_near(dist::normal_cdf(0.0,0.0,0.0),1.0,0.0,"zero scale inclusive policy");

// A finite average can survive an overflowing opposite-sign displacement.
for values in [[1.0e308,-1.0e308,0.0],[-1.0e308,1.0e308,0.0]] {
    let acc = s::new_welford();
    for value in values { acc = s::update_welford(acc,value); }
    test::assert(math_is_finite(acc.mean) && acc.mean == 0.0,"opposite finite Welford average must stay zero");
    test::assert(!math_is_finite(s::get_variance(acc)) && math_exact_gt(s::get_variance(acc),0.0),"unrepresentable variance stays positive infinity");
}


// A represented linear fit with finite intercept and predictions, even
// though the separate slope-times-abscissa intermediate exceeds binary64.
let huge_unit = 1.1235582092889474e307;
let huge_fit = r::fit_linear_regression([10.0*huge_unit,12.0*huge_unit],
                                        [8.0*huge_unit,12.0*huge_unit]);
test::assert(huge_fit.is_valid && math_is_finite(huge_fit.intercept),
    "finite affine intercept despite overflowing product");
test::assert_near(huge_fit.slope,2.0,1.0e-12,"exact wide slope");
test::assert_near(huge_fit.intercept/huge_unit,-12.0,1.0e-12,"wide finite intercept");
test::assert_near(r::predict(huge_fit,10.0*huge_unit)/huge_unit,8.0,1.0e-12,
    "wide finite fitted prediction");
