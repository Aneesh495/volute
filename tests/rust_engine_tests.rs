use volute::engine::VoluteEngine;
use volute::event::{Event, EventValue};
use volute::pipeline::stage::{Stage, StageKind};

#[test]
fn test_engine_eval_simple_math() {
    let engine = VoluteEngine::new();
    let script = "2 + 3 * 4";
    let res: i64 = engine.eval(script).expect("Eval failed");
    assert_eq!(res, 14);
}

#[test]
fn test_engine_crypto_package() {
    let engine = VoluteEngine::new();
    let script = r#"
        let s = "volute-stream";
        let h = sha256(s);
        let u = uuid_v4();
        h.len() == 64 && u.len() == 36
    "#;
    let res: bool = engine.eval(script).expect("Crypto package eval failed");
    assert!(res);
}

#[test]
fn test_engine_net_cidr_matching() {
    let engine = VoluteEngine::new();
    let script = r#"
        let match1 = ip_in_cidr("192.168.1.50", "192.168.1.0/24");
        let match2 = ip_in_cidr("10.0.0.1", "192.168.1.0/24");
        match1 && !match2
    "#;
    let res: bool = engine.eval(script).expect("Net package eval failed");
    assert!(res);
}

#[test]
fn test_engine_time_iso8601() {
    let engine = VoluteEngine::new();
    let script = r#"
        let ts_str = "2026-11-22T12:00:00Z";
        let ms = parse_iso8601_ms(ts_str);
        ms > 1700000000000
    "#;
    let res: bool = engine.eval(script).expect("Time package eval failed");
    assert!(res);
}

#[test]
fn test_engine_stats_calculations() {
    let engine = VoluteEngine::new();
    let script = r#"
        let arr = [10.0, 20.0, 30.0];
        let mean = calc_mean(arr);
        let variance = calc_variance(arr);
        (mean - 20.0).abs() < 0.001 && (variance - 100.0).abs() < 0.001
    "#;
    let res: bool = engine.eval(script).expect("Stats package eval failed");
    assert!(res);
}


#[test]
fn host_statistics_preserve_finite_extreme_means_and_sample_deviation() {
    let engine = VoluteEngine::new();
    let equal: f64 = engine.eval("calc_mean([1.0e308, 1.0e308])").unwrap();
    assert_eq!(equal, 1.0e308);
    for script in [
        "calc_mean([1.0e308, 1.0e308, -1.0e308, -1.0e308, 1.0])",
        "calc_mean([1.0e308, 1.0, -1.0e308, 1.0e308, -1.0e308])",
    ] {
        let mean: f64 = engine.eval(script).unwrap();
        assert!((mean - 0.2).abs() < 1.0e-15, "{mean}");
    }
    let deviation: f64 = engine.eval("calc_stddev([1.0e308, -1.0e308])").unwrap();
    assert!(deviation.is_finite() && (deviation / 1.0e308 - 2.0f64.sqrt()).abs() < 1.0e-15);
    let variance: f64 = engine.eval("calc_variance([1.0e308, -1.0e308])").unwrap();
    assert_eq!(variance, f64::INFINITY);
    let centered_extreme: f64 = engine.eval("calc_stddev([0.0, 1.7e308, -1.7e308, -1.7e308])").unwrap();
    assert!(centered_extreme.is_finite() && (centered_extreme / 1.7e308 - (11.0f64/12.0).sqrt()).abs() < 1.0e-15);
    let translated: f64 = engine.eval("calc_variance([1.0e16, 10000000000000002.0, 10000000000000004.0])").unwrap();
    assert_eq!(translated, 4.0);
    let mixed: f64 = engine.eval("calc_mean([2, \"skip\", 4.0])").unwrap();
    assert_eq!(mixed, 3.0);
}

#[test]
fn test_stage_filter_execution() {
    let engine = VoluteEngine::new();
    let script = r#"
        event["payload"]["latency_ms"] < 100.0 && event["payload"]["status"] == 200
    "#;
    let ast = engine.compile_script(script).expect("Compile failed");
    let stage = Stage::new("latency_check", StageKind::Filter, ast);

    let mut event = Event::new("http_request");
    event.set_field("status", EventValue::Int(200));
    event.set_field("latency_ms", EventValue::Float(45.2));

    let keep = stage.execute(&engine, &mut event).expect("Stage execution failed");
    assert!(keep);

    // Update with high latency
    event.set_field("latency_ms", EventValue::Float(250.0));
    let keep2 = stage.execute(&engine, &mut event).expect("Stage execution failed");
    assert!(!keep2);
}

#[test]
fn sliding_window_expires_late_events_behind_newer_arrivals() {
    use volute::{WindowBuffer, WindowType};

    let mut window = WindowBuffer::new(WindowType::Sliding {
        size_ms: 10,
        slide_ms: 15,
    });
    // The event at 101 ms arrives after the event at 108 ms.
    for milliseconds in [100, 108, 101] {
        let mut event = Event::new("sample");
        event.timestamp_ns = milliseconds * 1_000_000;
        assert!(window.push(event).is_none());
    }
    let mut event = Event::new("sample");
    event.timestamp_ns = 115 * 1_000_000;
    let emitted = window.push(event).expect("window should slide at 115 ms");
    let timestamps: Vec<_> = emitted.iter().map(|e| e.timestamp_ns / 1_000_000).collect();
    assert_eq!(timestamps, [108, 115]);
    assert_eq!(window.events.len(), 2);
}
