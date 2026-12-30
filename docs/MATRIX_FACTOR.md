# Native finite matrix factorization

The local Rhai module `lib/core/matrix.rhai` validates rectangular shape before transpose or multiplication. A mismatched or ragged matrix returns an empty result rather than dropping coefficients.

`lu_factor(A)` operates on finite, nonempty square matrices of order at most 64. It scales each row by its positive largest magnitude, then takes largest represented pivot magnitude in each column of the normalized matrix. The returned compact `lu` stores the strict lower multipliers and upper factors, with the diagonal of L implicit. For an ok result, `L*U = P*diag(1/scales)*A` up to floating arithmetic; `perm[i]` identifies the original row at factor row i. Status `singular` means a zero represented row or pivot, not a certified exact rank statement for arbitrary real matrices. Status `range` indicates an explicit detected loss of representability; this is not a universal numerical stability guarantee.

`lu_solve(A,B)` handles up to 64 right-hand-side columns, factors A once, applies the same row scales/permutation to B, and uses triangular substitution. A non-ok result contains no partial solution.

```sh
cargo run --locked -- eval 'import "lib/core/matrix" as mat; mat::lu_solve([[2,1],[1,3]], [[5],[7]]).solution'
```

The result should be approximately `[[1.6],[1.8]]`. Test the existing module using `cargo run --locked -- test tests`. This bounded abstract numerical module is not a certified solver for arbitrary ill-conditioned systems, and does not make any physical or domain-specific claims.

The deterministic source kit contains the Rhai matrix module, fixture tests and independent CLI test script. The hosted verification copies the built Volute binary to a separate install directory and runs the same independent cases against the root and extracted source. The kit requires a compatible already built Volute CLI, not the entire Rust host source. From the extracted root, run `volute test tests` and `python3 scripts/verify_matrix_cli.py /absolute/path/to/volute`.
