import "tests/cep_fixtures/absence_oracle" as oracle;
let comparisons = oracle::verify_range(81, 162);
print("Temporal absence oracle B: " + comparisons.to_string() + " clock outcomes");
