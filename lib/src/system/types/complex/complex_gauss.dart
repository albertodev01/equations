import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_gaussian_elimination}
/// Solves a system of linear equations with complex coefficients using the
/// Gaussian elimination algorithm, also known as row reduction.
///
/// It's the complex version of [GaussianElimination]: the system `Ax = b` is
/// transformed into an upper triangular form and then solved with back
/// substitution. With partial pivoting, the pivot is the element with the
/// largest modulus in its column (on or below the diagonal).
///
/// It works with any non-singular square matrix. To solve many systems with the
/// same matrix, use [ComplexLUSolver.solveFor] instead.
///
/// ## Example
///
/// ```dart
/// final solver = ComplexGaussianElimination(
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
/// ```
/// {@endtemplate}
final class ComplexGaussianElimination extends ComplexSystemSolver {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_gaussian_elimination}
  ///
  /// {@macro gaussian_elimination_parameters}
  new({
    required super.matrix,
    required super.knownValues,
    super.precision,
  });

  @override
  List<Complex> solve() {
    final n = size;
    final a = matrix.flattenData.toList(growable: false);
    final b = knownValues.toList(growable: false);
    final tolerance = precision * maxAbsValue(a.map((value) => value.abs()));

    // Forward elimination with partial pivoting
    for (var p = 0; p < n; ++p) {
      var pivotRow = p;
      var pivotAbs = a[n * p + p].abs();
      for (var i = p + 1; i < n; ++i) {
        final value = a[n * i + p].abs();
        if (value > pivotAbs) {
          pivotAbs = value;
          pivotRow = i;
        }
      }

      if (pivotAbs <= tolerance) {
        throw const SystemSolverException(
          'The matrix is singular or nearly singular.',
        );
      }

      if (pivotRow != p) {
        for (var j = p; j < n; ++j) {
          final temp = a[n * p + j];
          a[n * p + j] = a[n * pivotRow + j];
          a[n * pivotRow + j] = temp;
        }

        final temp = b[p];
        b[p] = b[pivotRow];
        b[pivotRow] = temp;
      }

      final pivot = a[n * p + p];
      for (var i = p + 1; i < n; ++i) {
        final factor = a[n * i + p] / pivot;
        if (factor == const Complex.zero()) {
          continue;
        }

        b[i] -= factor * b[p];
        for (var j = p + 1; j < n; ++j) {
          a[n * i + j] -= factor * a[n * p + j];
        }
      }
    }

    final solutions = List<Complex>.filled(n, const Complex.zero());
    for (var i = n - 1; i >= 0; --i) {
      var sum = b[i];
      for (var j = i + 1; j < n; ++j) {
        sum -= a[n * i + j] * solutions[j];
      }
      solutions[i] = sum / a[n * i + i];
    }

    return solutions;
  }
}
