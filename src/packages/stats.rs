use rhai::{Array, Dynamic, Engine};

pub fn register(engine: &mut Engine) {
    engine.register_fn("calc_mean", |arr: Array| stable_mean(&numeric(&arr)));
    engine.register_fn("calc_variance", |arr: Array| stable_dispersion(&numeric(&arr), true));
    engine.register_fn("calc_stddev", |arr: Array| stable_dispersion(&numeric(&arr), false));
}

// Keep the host API's existing behavior of skipping nonnumeric events.
fn numeric(arr: &[Dynamic]) -> Vec<f64> {
    arr.iter().filter_map(|val| val.as_float().ok().or_else(|| val.as_int().ok().map(|n| n as f64))).collect()
}

fn compensated(values: impl IntoIterator<Item=f64>) -> Option<f64> {
    let mut sum = 0.0f64;
    let mut correction = 0.0f64;
    for value in values {
        let next = sum + value;
        if !next.is_finite() { return None; }
        correction += if sum.abs() >= value.abs() {
            (sum - next) + value
        } else {
            (value - next) + sum
        };
        if !correction.is_finite() { return None; }
        sum = next;
    }
    let total = sum + correction;
    total.is_finite().then_some(total)
}

fn stable_mean(values: &[f64]) -> f64 {
    if values.is_empty() { return 0.0; }
    let n = values.len() as f64;
    if values.iter().any(|v| !v.is_finite()) {
        return values.iter().sum::<f64>() / n;
    }
    if let Some(sum) = compensated(values.iter().copied()) { return sum / n; }
    // Like signs can overflow before their opposites cancel. Balance the
    // represented terms before scaling, retaining small cancellation residuals.
    let (negative, positive): (Vec<f64>, Vec<f64>) =
        values.iter().copied().partition(|v| *v < 0.0);
    let mut ni = 0;
    let mut pi = 0;
    let mut order_sum = 0.0;
    let balanced = (0..values.len()).map(|_| {
        let v = if ni < negative.len() && (pi == positive.len() || order_sum > 0.0) {
            let v = negative[ni]; ni += 1; v
        } else {
            let v = positive[pi]; pi += 1; v
        };
        order_sum += v;
        v
    });
    if let Some(sum) = compensated(balanced) { return sum / n; }
    let scale = values.iter().map(|x| x.abs()).fold(0.0, f64::max);
    if scale == 0.0 { return 0.0; }
    let normalized = compensated(values.iter().map(|x| x / scale))
        .expect("bounded normalized finite sample");
    // The mean of finite values cannot exceed their maximum magnitude.
    ((normalized / n).clamp(-1.0, 1.0)) * scale
}

// Compute the sample dispersion from centered represented differences and
// rescale after squaring/averaging. A variance may overflow even when its
// standard deviation remains representable, so never sqrt an overflowed variance.
fn stable_dispersion(values: &[f64], squared: bool) -> f64 {
    if values.len() < 2 { return 0.0; }
    let denominator = (values.len() - 1) as f64;
    if values.iter().any(|v| !v.is_finite()) {
        let center = stable_mean(values);
        let variance = values.iter().map(|x| (x-center)*(x-center)).sum::<f64>() / denominator;
        return if squared { variance } else { variance.sqrt() };
    }
    let anchor = values[0];
    let mut shifted: Vec<f64> = values.iter().map(|x| x-anchor).collect();
    let mut factor = 1.0;
    if shifted.iter().any(|x| !x.is_finite()) {
        factor = values.iter().map(|x| x.abs()).fold(0.0, f64::max);
        shifted = values.iter().map(|x| x/factor).collect();
    } else {
        let residual_scale = shifted.iter().map(|x| x.abs()).fold(0.0, f64::max);
        if residual_scale > 0.0 && residual_scale < f64::MIN_POSITIVE {
            factor = f64::MIN_POSITIVE;
            shifted.iter_mut().for_each(|x| *x /= factor);
        }
    }
    let mut center = stable_mean(&shifted);
    // Finite anchor-relative shifts can still overflow when centered around
    // a mean of the opposite sign. Normalize before subtracting in that case.
    if shifted.iter().any(|x| !(x-center).is_finite()) {
        let normalizer = shifted.iter().map(|x| x.abs()).fold(0.0, f64::max);
        shifted.iter_mut().for_each(|x| *x /= normalizer);
        factor *= normalizer;
        center = stable_mean(&shifted);
    }
    shifted.iter_mut().for_each(|x| *x -= center);
    let scale = shifted.iter().map(|x| x.abs()).fold(0.0,f64::max);
    if scale == 0.0 { return 0.0; }
    let sum_sq = compensated(shifted.iter().map(|x| { let v=x/scale; v*v }))
        .expect("bounded squared normalized deviations");
    let mean_sq = sum_sq/denominator;
    if squared && factor == 1.0 {
        return (mean_sq*scale)*scale;
    }
    let deviation = (mean_sq.sqrt()*scale)*factor;
    if squared { deviation*deviation } else { deviation }
}
