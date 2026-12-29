import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/matrix_utils.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_cholesky_solver}
/// Solves a system of linear equations with complex coefficients using the
/// Cholesky decomposition method.
///
/// It's the complex version of [CholeskySolver]. A Hermitian positive-definite
/// matrix `A` is factored into the product of a lower triangular matrix `L` and
/// its conjugate transpose, `A = LL^H`, and then the system is solved in two
/// steps:
///
/// 1. **Forward substitution**: Solve `Ly = b` for `y`
/// 2. **Back substitution**: Solve `L^H x = y` for `x`
///
/// ## Requirements
///
/// The input matrix must be:
/// - Square (`n x n`)
/// - Hermitian (`A = A^H`, see [ComplexMatrix.isHermitian]). This is not the
///   same as symmetric: the elements on the diagonal must be real and the
///   others must be the conjugate of the element in the opposite position
/// - Positive-definite (all eigenvalues > 0)
///
/// The constructor throws a [SystemSolverException] if the matrix is not
/// square or not Hermitian. The [solve] method throws a
/// [SystemSolverException] if the matrix is not positive-definite or if it's
/// nearly singular.
///
/// ## Example
///
/// ```dart
/// final solver = ComplexCholeskySolver(
///   matrix: ComplexMatrix.fromData(
///     rows: 2,
///     columns: 2,
///     data: const [
///       [Complex.fromReal(4), Complex(1, 1)],
///       [Complex(1, -1), Complex.fromReal(3)],
///     ],
///   ),
///   knownValues: const [Complex(3, 1), Complex(1, 2)],
/// );
///
/// final solution = solver.solve();
/// // Returns: [1, 1i] (approximately)
/// ```
/// {@endtemplate}
final class ComplexCholeskySolver extends ComplexSystemSolver
    with ComplexMatrixUtils {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_cholesky_solver}
  ///
  /// Parameters:
  ///   - [matrix] is the matrix containing the equations (must be Hermitian
  ///     positive-definite);
  ///   - [knownValues] is the vector with the known values;
  ///   - [precision] determines the tolerance for numerical checks (defaults
  ///     to `1.0e-10`). Let `m` be the largest modulus in the matrix: the
  ///     matrix is considered Hermitian when the modulus of the difference
  ///     between `a(i, j)` and the conjugate of `a(j, i)` is at most
  ///     `precision * m` for every `i` and `j`, and nearly singular when the
  ///     square of an element on the diagonal of `L` is at most
  ///     `precision * m`.
  ///
  /// If the matrix is only Hermitian up to the tolerance, the system is solved
  /// using the elements below the main diagonal and the real part of the ones
  /// on the diagonal.
  ///
  /// Throws a [SystemSolverException] if:
  ///   - The matrix is not square, or
  ///   - The length of [knownValues] doesn't match the matrix size, or
  ///   - The matrix or [knownValues] contain NaN or infinite values, or
  ///   - The [precision] is negative, NaN or infinite, or
  ///   - The matrix is not Hermitian.
  new({
    required super.matrix,
    required super.knownValues,
    super.precision,
  }) {
    final n = size;
    final tolerance = _tolerance;

    for (var i = 0; i < n; ++i) {
      // The diagonal is included: its elements must be real.
      for (var j = i; j < n; ++j) {
        if ((matrix(i, j) - matrix(j, i).conjugate()).abs() > tolerance) {
          throw const SystemSolverException('The matrix must be Hermitian.');
        }
      }
    }
  }

  /// The absolute tolerance used for the numerical checks.
  double get _tolerance =>
      precision * maxAbsValue(matrix.flattenData.map((value) => value.abs()));

  /// The matrix to decompose. The constructor accepts matrices that are
  /// Hermitian up to rounding, so this is the exactly Hermitian matrix with the
  /// same lower triangle and the real part of the diagonal.
  ComplexMatrix _hermitianMatrix() {
    final n = size;

    return ComplexMatrix.fromFlattenedData(
      rows: n,
      columns: n,
      data: List<Complex>.generate(n * n, (k) {
        final i = k ~/ n;
        final j = k % n;

        if (i == j) {
          return Complex.fromReal(matrix(i, i).real);
        }

        return i > j ? matrix(i, j) : matrix(j, i).conjugate();
      }),
    );
  }

  @override
  List<Complex> solve() {
    final [lower, upper] = _hermitianMatrix().choleskyDecomposition();

    // The diagonal of L is always real.
    final tolerance = _tolerance;
    for (var i = 0; i < size; ++i) {
      final diagonal = lower(i, i).real;
      if (diagonal * diagonal <= tolerance) {
        throw const SystemSolverException(
          'The matrix is singular or nearly singular.',
        );
      }
    }

    // Ly = b
    final y = forwardSubstitution(lower.toListOfList(), knownValues);
    // L^H x = y
    return backSubstitution(upper.toListOfList(), y);
  }
}
