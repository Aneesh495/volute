import "lib/core/matrix" as mat;
import "lib/testing/assert" as test;
let swapped = mat::lu_factor([[0.0, 2.0, 1.0], [4.0, 1.0, 1.0], [2.0, 1.0, 3.0]]);
test::assert_eq(swapped.status, "ok", "three-by-three pivoted factor");
test::assert_eq(swapped.perm[0], 1, "first row swap");
let big_small = mat::lu_factor([[1.0e300,0.0],[0.0,1.0e-300]]);
test::assert_eq(big_small.status, "ok", "row scaling retains finite extreme diagonal");
test::assert_near(big_small.lu[1][1],1.0,1.0e-15,"small normalized diagonal");
test::assert_eq(mat::lu_factor([[1.0e300,1.0e-300],[0.0,1.0]]).status, "range", "refuse lost nonzero coefficient");
test::assert_eq(mat::lu_factor([[1.0,2.0]]).status,"invalid","nonsquare factor");
test::assert_eq(mat::lu_factor([[1.0,"x"],[0.0,1.0]]).status,"invalid","nonnumeric factor");

for seed in 0..24 {
    let values = mat::zeros(3,3);
    for i in 0..3 {
        for j in 0..3 {
            values[i][j] = if i == j { (12+i)*1.0 } else { ((seed*7+i*3+j*5)%7-3)*1.0 };
        }
    }
    let shift = seed % 3;
    let shuffled = [values[shift],values[(shift+1)%3],values[(shift+2)%3]];
    let f = mat::lu_factor(shuffled);
    test::assert_eq(f.status,"ok","strict diagonal dominance before permutation");
    for i in 0..3 {
        for j in 0..3 {
            let sum = 0.0;
            for k in 0..3 {
                let l = if i == k { 1.0 } else if i > k { f.lu[i][k] } else { 0.0 };
                let u = if k <= j { f.lu[k][j] } else { 0.0 };
                sum += l*u;
            }
            let original = f.perm[i];
            test::assert_near(sum,shuffled[original][j]/f.scales[original],1.0e-12,"independent three-by-three reconstruction");
        }
    }
}
