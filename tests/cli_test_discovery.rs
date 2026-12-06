use std::{fs, process::Command};

#[test]
fn cli_test_rejects_a_missing_path_and_an_empty_directory() {
    let dir = std::env::temp_dir().join(format!("volute-test-discovery-{}", std::process::id()));
    fs::create_dir(&dir).unwrap();
    let missing = dir.join("nonexistent");
    let outputs: Vec<_> = [&missing, &dir].into_iter()
        .map(|path| Command::new(env!("CARGO_BIN_EXE_volute")).arg("test").arg(path).output().unwrap())
        .collect();
    fs::remove_dir(&dir).unwrap();
    for output in outputs {
        assert!(!output.status.success());
        assert!(String::from_utf8_lossy(&output.stderr).contains("No Rhai test suites found"));
    }
}
