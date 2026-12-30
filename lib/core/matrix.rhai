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
