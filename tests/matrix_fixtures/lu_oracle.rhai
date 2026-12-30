import "lib/core/matrix" as mat;
import "lib/testing/assert" as test;
fn check(lo, hi, expected_non) {
let controls = 0;
let nonsingular = 0;
for a in lo..hi {
    for b in -2..=2 {
        for c in -2..=2 {
            for d in -2..=2 {
                let values = [[a * 1.0, b * 1.0], [c * 1.0, d * 1.0]];
                let f = mat::lu_factor(values);
                let determinant = a*d-b*c;
                if determinant == 0 {
                    test::assert_eq(f.status, "singular", "literal zero determinant classification");
                } else {
                    nonsingular += 1;
                    test::assert_eq(f.status, "ok", "literal nonzero determinant classification");
                    test::assert(f.perm[0] != f.perm[1], "permutation is bijective");
                    for i in 0..2 {
                        for j in 0..2 {
                            let actual = 0.0;
                            for k in 0..2 {
                                let l = if i == k { 1.0 } else if i > k { f.lu[i][k] } else { 0.0 };
                                let u = if k <= j { f.lu[k][j] } else { 0.0 };
                                actual += l*u;
                            }
                            let original = f.perm[i];
                            test::assert_near(actual, values[original][j]/f.scales[original], 1.0e-12, "independent LU reconstruction");
                        }
                    }
                }
                controls += 1;
            }
        }
    }
}
test::assert_eq(controls, (hi-lo)*125, "exhaustive two-by-two matrix controls");
test::assert_eq(nonsingular, expected_non, "independent nonzero determinant count");

}
