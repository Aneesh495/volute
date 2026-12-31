use serde_json::{json, Value};
use std::{fs, path::Path, process::{Command, Output}, sync::atomic::{AtomicUsize, Ordering}};
static NEXT: AtomicUsize = AtomicUsize::new(0);
fn invoke(value: &Value) -> Output {
    let path = std::env::temp_dir().join(format!("volute-cep-{}-{}.json", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
    fs::write(&path, serde_json::to_vec(value).unwrap()).unwrap();
    let output = Command::new(env!("CARGO_BIN_EXE_volute"))
        .current_dir(env!("CARGO_MANIFEST_DIR")).arg("cep-replay").arg(&path).output().unwrap();
    fs::remove_file(path).unwrap();
    output
}

#[test]
fn replay_matches_mixed_rule_outcomes_and_is_byte_stable() {
    let fixture: Value = serde_json::from_str(include_str!("../examples/cep_replay.json")).unwrap();
    let first = invoke(&fixture);
    assert!(first.status.success(), "{}", String::from_utf8_lossy(&first.stderr));
    let second = invoke(&fixture);
    assert!(second.status.success());
    assert_eq!(first.stdout, second.stdout);
    let actual: Value = serde_json::from_slice(&first.stdout).unwrap();
    let rows = actual["steps"].as_array().unwrap();
    assert_eq!(actual["schema_version"], 1);
    assert_eq!(actual["last_timestamp_ns"], 3000001);
    assert_eq!(rows.len(), 6);
    let counts: Vec<_> = rows.iter().map(|row| row["alerts"].as_array().unwrap().len()).collect();
    assert_eq!(counts, vec![0,1,0,1,0,0]);
    assert_eq!(rows[1]["alerts"][0]["rule_id"], 1);
    assert_eq!(rows[1]["alerts"][0]["pattern"], "count_threshold");
    assert_eq!(rows[3]["alerts"][0]["rule_id"], 0);
    assert_eq!(rows[3]["alerts"][0]["first_event"]["id"], "a");
    assert_eq!(rows[3]["alerts"][0]["timestamp_ns"], 2000001);
    assert_eq!(actual["pending_absence"], json!([{"rule_id":0,"pending":0}]));
}

#[test]
fn reject_invalid_document_without_partial_stdout() {
    let base: Value = serde_json::from_str(include_str!("../examples/cep_replay.json")).unwrap();
    let mut late = base.clone();
    late["steps"][4]["timestamp_ns"] = json!(0);
    let mut unknown = base.clone();
    unknown["steps"][0]["kind"] = json!("unknown");
    let mut overflow = base.clone();
    overflow["rules"][0]["max_pending"] = json!(1);
    let mut invalid_rule = base.clone();
    invalid_rule["rules"][1]["threshold"] = json!(0);
    let mut malformed = base.clone();
    malformed["steps"][0]["surprise"] = json!(true);
    for case in [late, unknown, overflow, invalid_rule, malformed] {
        let result = invoke(&case);
        assert!(!result.status.success());
        assert!(result.stdout.is_empty(), "must not emit a partial receipt");
        assert!(!result.stderr.is_empty());
    }
}

#[test]
fn replay_treats_labels_as_data_and_runs_outside_checkout() {
    let marker = r#"item"; throw "not code"#;
    let input = json!({
        "rules": [{"kind":"count_threshold","target":marker,"threshold":1,"window_ms":0}],
        "steps": [{"kind":"event","id":marker,"topic":marker,"timestamp_ns":0}]
    });
    let expected = invoke(&input);
    assert!(expected.status.success(), "{}", String::from_utf8_lossy(&expected.stderr));
    let decoded: Value = serde_json::from_slice(&expected.stdout).unwrap();
    assert_eq!(decoded["steps"][0]["alerts"][0]["event"]["id"], marker);
    let dir = std::env::temp_dir().join(format!("volute-cep-detached-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
    fs::create_dir_all(dir.join("lib/cep")).unwrap();
    for name in ["pattern.rhai", "evaluator.rhai", "replay.rhai"] {
        fs::copy(Path::new(env!("CARGO_MANIFEST_DIR")).join("lib/cep").join(name), dir.join("lib/cep").join(name)).unwrap();
    }
    fs::write(dir.join("trace.json"), serde_json::to_vec(&input).unwrap()).unwrap();
    let actual = Command::new(env!("CARGO_BIN_EXE_volute"))
        .current_dir(&dir).arg("cep-replay").arg("trace.json").output().unwrap();
    fs::remove_dir_all(dir).unwrap();
    assert!(actual.status.success(), "{}", String::from_utf8_lossy(&actual.stderr));
    assert_eq!(actual.stdout, expected.stdout);
}

#[test]
fn sequence_replay_uses_exact_duration_and_rejects_capacity_overflow() {
    let mut input = json!({
        "rules": [{"kind":"followed_by","first":"a","second":"b","window_ms":2,"max_pending":1}],
        "steps": [
            {"kind":"event","id":"first","topic":"a","timestamp_ns":999999},
            {"kind":"event","id":"second","topic":"b","timestamp_ns":1000000},
            {"kind":"event","id":"third","topic":"a","timestamp_ns":1000000},
            {"kind":"tick","timestamp_ns":3000001},
            {"kind":"event","id":"late","topic":"b","timestamp_ns":3000001},
            {"kind":"event","id":"pending","topic":"a","timestamp_ns":3000001}
        ]
    });
    let result = invoke(&input);
    assert!(result.status.success(), "{}", String::from_utf8_lossy(&result.stderr));
    let receipt: Value = serde_json::from_slice(&result.stdout).unwrap();
    assert_eq!(receipt["steps"][1]["alerts"][0]["elapsed_ns"], 1);
    assert_eq!(receipt["steps"][1]["alerts"][0]["elapsed_ms"], 0);
    assert_eq!(receipt["steps"][1]["alerts"][0]["rule_id"], 0);
    assert_eq!(receipt["steps"][4]["alerts"], json!([]));
    assert_eq!(receipt["pending_sequences"], json!([{"rule_id":0,"pending":1}]));
    input["steps"].as_array_mut().unwrap().push(json!({"kind":"event","id":"overflow","topic":"a","timestamp_ns":3000001}));
    let result = invoke(&input);
    assert!(!result.status.success());
    assert!(result.stdout.is_empty());
}
