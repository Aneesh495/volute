import "tests/cep_fixtures/absence_oracle" as oracle;
let comparisons = oracle::verify_range(162, 243);
print("Temporal absence oracle C: " + comparisons.to_string() + " clock outcomes");
