/*
 * Matrix Algebra and Linear Transformation Engine
 *
 * Implements matrix creation, transpose, multiplication, and determinant.
 */

// Create M x N zero matrix
fn zeros(rows, cols) {
    let mat = [];
    for r in 0..rows {
        let row = [];
        for c in 0..cols {
            row.push(0.0);
        }
        mat.push(row);
    }
    return mat;
}

// Create N x N identity matrix
fn eye(n) {
    let mat = zeros(n, n);
    for i in 0..n {
        mat[i][i] = 1.0;
    }
    return mat;
}

// Inspect both dimensions before an operation, including rows beyond the first.
fn matrix_shape(mat) {
    if type_of(mat) != "array" { return #{ valid: false, rows: 0, cols: 0 }; }
    if mat.is_empty() { return #{ valid: true, rows: 0, cols: 0 }; }
    if type_of(mat[0]) != "array" { return #{ valid: false, rows: 0, cols: 0 }; }
    let cols = mat[0].len();
    for row in mat {
        if type_of(row) != "array" || row.len() != cols {
            return #{ valid: false, rows: 0, cols: 0 };
        }
    }
    return #{ valid: true, rows: mat.len(), cols: cols };
}

// Transpose M x N matrix to N x M matrix
fn transpose(mat) {
    let shape = matrix_shape(mat);
    if !shape.valid || shape.rows == 0 { return []; }
    let rows = shape.rows;
    let cols = shape.cols;
    let res = zeros(cols, rows);

    for r in 0..rows {
        for c in 0..cols {
            res[c][r] = mat[r][c] * 1.0;
        }
    }
    return res;
}

// Matrix multiplication A (M x K) * B (K x N) -> (M x N)
fn mat_mul(a, b) {
    let sa = matrix_shape(a);
    let sb = matrix_shape(b);
    if !sa.valid || !sb.valid || sa.rows == 0 || sb.rows == 0 { return []; }
    let rows_a = sa.rows;
    let cols_a = sa.cols;
    let rows_b = sb.rows;
    let cols_b = sb.cols;

    if cols_a != rows_b {
        return [];
    }

    let res = zeros(rows_a, cols_b);

    for i in 0..rows_a {
        for j in 0..cols_b {
            let sum = 0.0;
            for k in 0..cols_a {
                sum += (a[i][k] * 1.0) * (b[k][j] * 1.0);
            }
            res[i][j] = sum;
        }
    }
    return res;
}

// For three finite factors, pairing the smallest and largest magnitudes first
// avoids a range loss caused solely by multiplying the two extremes of the
// same sign in log-magnitude. The general cofactor path is unchanged.
fn pivot_magnitude(x) { x.abs() }
fn pivot_zero(x) { math_is_finite(x) && !math_exact_gt(x.abs(), 0.0) }

fn triangular_pivot_product(a, b, c) {
    let x = a;
    let y = b;
    let z = c;
    if pivot_zero(x) || pivot_zero(y) || pivot_zero(z) { return 0.0; }
    if math_exact_gt(pivot_magnitude(x), pivot_magnitude(y)) { let t = x; x = y; y = t; }
    if math_exact_gt(pivot_magnitude(y), pivot_magnitude(z)) { let t = y; y = z; z = t; }
    if math_exact_gt(pivot_magnitude(x), pivot_magnitude(y)) { let t = x; x = y; y = t; }
    return (x * z) * y;
}

// Compute determinant of 3x3 matrix via Sarrus rule
fn det_3x3(m) {
    let a = m[0][0] * 1.0;
    let b = m[0][1] * 1.0;
    let c = m[0][2] * 1.0;
    let d = m[1][0] * 1.0;
    let e = m[1][1] * 1.0;
    let f = m[1][2] * 1.0;
    let g = m[2][0] * 1.0;
    let h = m[2][1] * 1.0;
    let i = m[2][2] * 1.0;

    let upper = pivot_zero(d) && pivot_zero(g) && pivot_zero(h);
    let lower = pivot_zero(b) && pivot_zero(c) && pivot_zero(f);
    if (upper || lower)
        && math_is_finite(a) && math_is_finite(b) && math_is_finite(c)
        && math_is_finite(d) && math_is_finite(e) && math_is_finite(f)
        && math_is_finite(g) && math_is_finite(h) && math_is_finite(i) {
        return triangular_pivot_product(a, e, i);
    }
    return a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g);
}

// Scaled partial-pivot factorization of a finite, nonempty square matrix.
// For an ok result: L*U = P*diag(1/scales)*A, where perm[i] is the original
// row at factor row i. The diagonal of L is implicit. No numerical rank
// tolerance is applied: singular means an exactly zero represented pivot.
fn matrix_numeric(value) {
    let kind = type_of(value);
    return kind == "i64" || kind == "i32" || kind == "f64" || kind == "f32";
}

fn lu_factor(a) {
    let shape = matrix_shape(a);
    if !shape.valid || shape.rows != shape.cols || shape.rows == 0 || shape.rows > 64 {
        return #{ status: "invalid", reason: "expected a nonempty square matrix of order at most 64" };
    }
    let n = shape.rows;
    let lu = zeros(n, n);
    let scales = [];
    let perm = [];
    for i in 0..n {
        let scale = 0.0;
        for j in 0..n {
            if !matrix_numeric(a[i][j]) { return #{ status: "invalid", reason: "nonnumeric coefficient" }; }
            let x = a[i][j] * 1.0;
            if !math_is_finite(x) { return #{ status: "invalid", reason: "nonfinite coefficient" }; }
            if math_exact_gt(x.abs(), scale) { scale = x.abs(); }
        }
        if !math_exact_gt(scale, 0.0) { return #{ status: "singular", reason: "zero row" }; }
        scales.push(scale);
        perm.push(i);
        for j in 0..n {
            let x = a[i][j] * 1.0;
            let y = x / scale;
            if math_exact_gt(x.abs(), 0.0) && !math_exact_gt(y.abs(), 0.0) {
                return #{ status: "range", reason: "row normalization loses nonzero coefficient" };
            }
            lu[i][j] = y;
        }
    }
    let swaps = 0;
    for k in 0..n {
        let pivot = k;
        for i in (k+1)..n {
            if math_exact_gt(lu[i][k].abs(), lu[pivot][k].abs()) { pivot = i; }
        }
        if !math_exact_gt(lu[pivot][k].abs(), 0.0) {
            return #{ status: "singular", reason: "zero represented pivot" };
        }
        if pivot != k {
            let row = lu[k]; lu[k] = lu[pivot]; lu[pivot] = row;
            let id = perm[k]; perm[k] = perm[pivot]; perm[pivot] = id;
            swaps += 1;
        }
        for i in (k+1)..n {
            let multiplier = lu[i][k] / lu[k][k];
            if !math_is_finite(multiplier) ||
                (math_exact_gt(lu[i][k].abs(), 0.0) && !math_exact_gt(multiplier.abs(), 0.0)) {
                return #{ status: "range", reason: "elimination multiplier outside represented range" };
            }
            lu[i][k] = multiplier;
            for j in (k+1)..n {
                let value = math_fma(-multiplier, lu[k][j], lu[i][j]);
                if !math_is_finite(value) { return #{ status: "range", reason: "nonfinite elimination" }; }
                lu[i][j] = value;
            }
        }
    }
    return #{ status: "ok", size: n, scales: scales, perm: perm, lu: lu, swaps: swaps };
}

// Solve A*X=B for a rectangular collection of right-hand sides. Factor A
// once, scale and permute B in the same row convention, then use triangular
// forward/back substitution. A non-ok result exposes no partial solution.
fn lu_solve(a, b) {
    let sa = matrix_shape(a);
    let sb = matrix_shape(b);
    if !sa.valid || !sb.valid || sa.rows != sb.rows || sb.cols == 0 || sb.cols > 64 {
        return #{ status: "invalid", reason: "right-hand side shape does not match matrix" };
    }
    let f = lu_factor(a);
    if f.status != "ok" { return f; }
    let n = f.size;
    let nrhs = sb.cols;
    let y = zeros(n, nrhs);
    let x = zeros(n, nrhs);
    for i in 0..n {
        let original = f.perm[i];
        for col in 0..nrhs {
            if !matrix_numeric(b[original][col]) {
                return #{ status: "invalid", reason: "nonnumeric right-hand side" };
            }
            let raw = b[original][col] * 1.0;
            if !math_is_finite(raw) {
                return #{ status: "invalid", reason: "nonfinite right-hand side" };
            }
            let value = raw / f.scales[original];
            if !math_is_finite(value) ||
                (math_exact_gt(raw.abs(), 0.0) && !math_exact_gt(value.abs(), 0.0)) {
                return #{ status: "range", reason: "right-hand side scaling outside represented range" };
            }
            for j in 0..i {
                value = math_fma(-f.lu[i][j], y[j][col], value);
                if !math_is_finite(value) { return #{ status: "range", reason: "nonfinite forward substitution" }; }
            }
            y[i][col] = value;
        }
    }
    for offset in 0..n {
        let i = n - 1 - offset;
        for col in 0..nrhs {
            let value = y[i][col];
            for j in (i+1)..n {
                value = math_fma(-f.lu[i][j], x[j][col], value);
                if !math_is_finite(value) { return #{ status: "range", reason: "nonfinite backward substitution" }; }
            }
            let answer = value / f.lu[i][i];
            if !math_is_finite(answer) ||
                (math_exact_gt(value.abs(), 0.0) && !math_exact_gt(answer.abs(), 0.0)) {
                return #{ status: "range", reason: "solution outside represented range" };
            }
            x[i][col] = answer;
        }
    }
    return #{ status: "ok", solution: x, factor: f };
}
