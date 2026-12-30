import "lib/core/matrix" as mat;
import "lib/testing/assert" as test;

// Invalid ragged inputs must not silently drop coefficients or index outside a row.
test::assert_eq(mat::transpose([[1.0], [2.0, 3.0]]).len(), 0, "ragged transpose rejects later wider row");
test::assert_eq(mat::transpose([[1.0, 2.0], [3.0]]).len(), 0, "ragged transpose rejects shorter row");
test::assert_eq(mat::mat_mul([[1.0, 2.0], [3.0, 4.0, 5.0]], [[1.0], [2.0]]).len(), 0, "ragged left matrix is rejected");
test::assert_eq(mat::mat_mul([[1.0, 2.0]], [[1.0], [2.0, 3.0]]).len(), 0, "ragged right matrix is rejected");
test::assert_eq(mat::mat_mul([[1.0, 2.0]], [[1.0]]).len(), 0, "incompatible inner dimension is rejected");
let transposed = mat::transpose([[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]]);
test::assert_eq(transposed.len(), 3, "ordinary non-square transpose rows");
test::assert_eq(transposed[2][1], 6.0, "ordinary non-square transpose coefficient");
let product = mat::mat_mul([[1.0, 2.0]], [[3.0, 4.0], [5.0, 6.0]]);
test::assert_eq(product[0][0], 13.0, "ordinary rectangular product first");
test::assert_eq(product[0][1], 16.0, "ordinary rectangular product second");
