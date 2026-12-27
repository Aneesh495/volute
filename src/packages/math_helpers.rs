use rhai::Engine;

pub fn register(engine: &mut Engine) {
    // Rhai language-level float comparisons use an approximate equality
    // policy. The scaled norm needs exact ordering at the origin.
    engine.register_fn("math_exact_gt", |a: f64, b: f64| -> bool { a > b });
    engine.register_fn("math_is_finite", |a: f64| -> bool { a.is_finite() });
    engine.register_fn("math_fma", |a: f64, b: f64, c: f64| -> f64 { a.mul_add(b, c) });
    engine.register_fn("atan2", |y: f64, x: f64| -> f64 {
        y.atan2(x)
    });

    engine.register_fn("sin", |x: f64| -> f64 {
        x.sin()
    });

    engine.register_fn("cos", |x: f64| -> f64 {
        x.cos()
    });

    engine.register_fn("sqrt", |x: f64| -> f64 {
        x.sqrt()
    });

    engine.register_fn("ln", |x: f64| -> f64 {
        x.ln()
    });
}
