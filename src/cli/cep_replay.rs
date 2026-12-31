use crate::engine::VoluteEngine;
use serde::{Deserialize, Serialize};
use std::{fs::File, io::{self, Read}, path::Path};

const MAX_BYTES: usize = 1_048_576;
const MAX_RULES: usize = 32;
const MAX_STEPS: usize = 256;

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Trace {
    rules: Vec<Rule>,
    steps: Vec<Step>,
}

#[derive(Deserialize, Serialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
enum Rule {
    Absence {
        initial: String,
        expected: String,
        window_ms: i64,
        #[serde(skip_serializing_if = "Option::is_none")]
        max_pending: Option<i64>,
    },
    FollowedBy {
        first: String,
        second: String,
        window_ms: i64,
        #[serde(skip_serializing_if = "Option::is_none")]
        max_pending: Option<i64>,
    },
    CountThreshold { target: String, threshold: i64, window_ms: i64 },
}

#[derive(Deserialize, Serialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
enum Step {
    Event { id: String, topic: String, timestamp_ns: i64 },
    Tick { timestamp_ns: i64 },
}

fn invalid(message: &'static str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message)
}

fn valid_label(label: &str) -> bool {
    !label.is_empty() && label.len() <= 128
}

pub(super) fn run(engine: &VoluteEngine, path: &Path) -> Result<(), Box<dyn std::error::Error>> {
    let mut bytes = Vec::new();
    File::open(path)?.take((MAX_BYTES + 1) as u64).read_to_end(&mut bytes)?;
    if bytes.len() > MAX_BYTES { return Err(invalid("CEP input exceeds 1 MiB").into()); }
    let input: Trace = serde_json::from_slice(&bytes)?;
    if input.rules.is_empty() || input.rules.len() > MAX_RULES || input.steps.len() > MAX_STEPS {
        return Err(invalid("CEP replay requires 1..32 rules and at most 256 steps").into());
    }
    let valid_rules = input.rules.iter().all(|rule| match rule {
        Rule::Absence { initial, expected, .. } => valid_label(initial) && valid_label(expected),
        Rule::FollowedBy { first, second, .. } => valid_label(first) && valid_label(second),
        Rule::CountThreshold { target, .. } => valid_label(target),
    });
    let valid_steps = input.steps.iter().all(|step| match step {
        Step::Event { id, topic, .. } => valid_label(id) && valid_label(topic),
        Step::Tick { .. } => true,
    });
    if !valid_rules || !valid_steps { return Err(invalid("CEP labels must be 1..128 UTF-8 bytes").into()); }
    // Bind structured input as a value, not executable source text.
    let mut scope = rhai::Scope::new();
    scope.push_dynamic("input", rhai::serde::to_dynamic(&input)?);
    let ast = engine.compile_script(r#"import "lib/cep/replay" as replay; replay::run(input)"#)?;
    let result = engine.eval_ast_with_scope::<rhai::Dynamic>(&mut scope, &ast)?;
    let receipt: serde_json::Value = rhai::serde::from_dynamic(&result)?;
    // Publish a single complete receipt only after all steps succeed.
    println!("{}", serde_json::to_string(&receipt)?);
    Ok(())
}
