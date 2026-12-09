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

#[test]
fn cli_test_ignores_directories_named_like_scripts() {
    let dir = std::env::temp_dir().join(format!("volute-test-directory-{}", std::process::id()));
    fs::create_dir_all(dir.join("fixtures.rhai")).unwrap();
    fs::write(dir.join("suite.rhai"), "40 + 2").unwrap();
    let output = Command::new(env!("CARGO_BIN_EXE_volute"))
        .arg("test")
        .arg(&dir)
        .output()
        .unwrap();
    fs::remove_dir_all(dir).unwrap();
    assert!(output.status.success(), "{}", String::from_utf8_lossy(&output.stderr));
    assert!(String::from_utf8_lossy(&output.stdout).contains("1 passed, 0 failed, 1 total"));
}
