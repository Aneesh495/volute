import "lib/core/matrix" as mat;
import "lib/testing/assert" as test;

let count = 0;
for b in -2..=2 {
    for c in -2..=2 {
        for d in -2..=2 {
            // Independently construct three RHS columns from known signed integer answers.
            let a = 1;
            if a*d-b*c != 0 {
                let aa = [[a*1.0,b*1.0],[c*1.0,d*1.0]];
                let rhs = [[(2*a-b)*1.0,(-a+3*b)*1.0,b*1.0],[(2*c-d)*1.0,(-c+3*d)*1.0,d*1.0]];
                let out = mat::lu_solve(aa,rhs);
                test::assert_eq(out.status,"ok","literal system solves");
                let expected = [[2.0,-1.0,0.0],[-1.0,3.0,1.0]];
                for i in 0..2 {
                    for j in 0..3 {
                        test::assert_near(out.solution[i][j],expected[i][j],1.0e-12,"literal solution coefficient");
                    }
                }
                count += 1;
            }
        }
    }
}
test::assert_eq(count, 104, "independent nonsingular system count");
let a = [[0.0,2.0,1.0],[4.0,1.0,1.0],[2.0,1.0,3.0]];
let rhs = [[8.0],[3.0],[12.0]];
let solved = mat::lu_solve(a,rhs);
test::assert_eq(solved.status,"ok","three-by-three pivoted solve");
// This independent residual loop does not reuse mat_mul or solver substitution.
for i in 0..3 {
    let observed = 0.0;
    for j in 0..3 { observed += a[i][j] * solved.solution[j][0]; }
    test::assert_near(observed,rhs[i][0],1.0e-12,"three-by-three direct residual");
}
let scale = mat::lu_solve([[1.0e300,0.0],[0.0,1.0e-300]], [[2.0e300],[-3.0e-300]]);
test::assert_eq(scale.status,"ok","extreme row-scaled system retains finite answer");
test::assert_near(scale.solution[0][0],2.0,1.0e-12,"large scale solution");
test::assert_near(scale.solution[1][0],-3.0,1.0e-12,"small scale solution");
test::assert_eq(mat::lu_solve([[1.0,2.0],[2.0,4.0]],[[1.0],[2.0]]).status,"singular","singular solve explicit");
test::assert_eq(mat::lu_solve([[1.0,0.0],[0.0,1.0]],[[1.0]]).status,"invalid","wrong row count");
test::assert_eq(mat::lu_solve([[1.0]],[[1.0e308,1.0]]).status,"ok","two right hand sides");
test::assert_eq(mat::lu_solve([[1.0e-300]],[[1.0e300]]).status,"range","unrepresentable solution fails closed");
