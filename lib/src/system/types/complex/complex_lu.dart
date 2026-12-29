import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/matrix_utils.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_lu_solver}
/// Solves a system of linear equations with complex coefficients using the LU
/// decomposition method.
///
/// It's the complex version of [LUSolver]. The matrix is factored with partial
/// pivoting into `PA = LU` and then the system is solved in two steps:
///
/// 1. **Forward substitution**: Solve `Ly = Pb` for `y`
/// 2. **Back substitution**: Solve `Ux = y` for `x`
///
/// The factorization is computed the first time it's needed and then reused,
/// so [solveFor] can solve other systems with the same matrix (and different
/// known values) in `O(n^2)` operations instead of `O(n^3)`.
///
/// The [solve] and [solveFor] methods throw a [SystemSolverException] if the
/// matrix is singular or nearly singular.
///
/// ## Example
///
/// ```dart
/// final solver = ComplexLUSolver(
///   matrix: ComplexMatrix.fromData(
///     rows: 3,
///     columns: 3,
///     data: const [
///       [Complex(2, 1), Complex.fromReal(1), Complex(0, -1)],
///       [Complex.fromReal(1), Complex(3, -1), Complex.fromReal(2)],
///       [Complex.zero(), Complex(0, 2), Complex.fromReal(4)],
///     ],
///   ),
///   knownValues: const [Complex(1, 4), Complex(9, -8), Complex(2, -2)],
/// );
///
/// final solution = solver.solve();
/// // Returns: [1 + 2i, 3 - 1i, -2i] (approximately)
///
/// // Reuses the factorization of the matrix
/// final other = solver.solveFor(
///   const [Complex.fromReal(3), Complex(6, -1), Complex(4, 2)],
/// );
/// // Returns: [1, 1, 1] (approximately)
/// ```
/// {@endtemplate}
final class ComplexLUSolver extends ComplexSystemSolver
    with ComplexMatrixUtils {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_lu_solver}
  ///
  /// {@macro lu_solver_parameters}
  new({
    required super.matrix,
    required super.knownValues,
    super.precision,
  });

  /// The `L` and `U` factors (as lists of rows) and the row permutation of
  /// `PA = LU`, computed once and reused by [solveFor].
  late final ({
    List<List<Complex>> lower,
    List<List<Complex>> upper,
    List<int> permutation,
  })
  _factors = _factorize();

  /// Computes the LU factorization of [matrix] and makes sure that the matrix
  /// is not singular.
  ({
    List<List<Complex>> lower,
    List<List<Complex>> upper,
    List<int> permutation,
  })
  _factorize() {
    final lu = matrix.luDecomposition();
    final upper = lu[1];
    final permutationMatrix = lu[2];
    final n = size;

    final tolerance =
        precision * maxAbsValue(matrix.flattenData.map((value) => value.abs()));
    for (var i = 0; i < n; ++i) {
      if (upper(i, i).abs() <= tolerance) {
        throw const SystemSolverException(
          'The matrix is singular or nearly singular.',
        );
      }
    }
    final permutation = List<int>.generate(
      n,
      (i) => Iterable<int>.generate(
        n,
      ).firstWhere((j) => permutationMatrix(i, j) == const Complex.fromReal(1)),
      growable: false,
    );

    return (
      lower: lu.first.toListOfList(),
      upper: upper.toListOfList(),
      permutation: permutation,
    );
  }

  @override
  List<Complex> solve() => solveFor(knownValues);

  /// {@macro lu_solver_solve_for}
  List<Complex> solveFor(List<Complex> knownValues) {
    if (knownValues.length != size) {
      throw const SystemSolverException(
        'The known values vector must have the same size as the matrix.',
      );
    }

    if (!knownValues.every(isFiniteComplex)) {
      throw const SystemSolverException(
        'The known values vector must contain only finite values.',
      );
    }

    final factors = _factors;
    final permuted = factors.permutation
        .map((j) => knownValues[j])
        .toList(growable: false);

    // Ly = Pb
    final y = forwardSubstitution(factors.lower, permuted);
    // Ux = y
    return backSubstitution(factors.upper, y);
  }
}
