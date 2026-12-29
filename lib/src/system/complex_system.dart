import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_system_solver}
/// An abstract class that represents a system of linear equations with complex
/// coefficients. It's the complex counterpart of [SystemSolver], which only
/// works with real numbers.
///
/// There **must** be `n` equations in `n` unknowns. The system is written in
/// the form `Ax = b`, where `A` is a square [ComplexMatrix] and `b` is the
/// vector of the known values. The method [solve] returns the `x` vector.
///
/// The algorithms are the same used by the real solvers. Wherever these compare
/// absolute values (to choose a pivot, to detect singular matrices or to check
/// the convergence), the complex solvers compare the modulus of the numbers.
///
/// ## Available Solvers
///
/// - [ComplexGaussianElimination]: Direct method using row reduction;
/// - [ComplexLUSolver]: Direct method using LU decomposition;
/// - [ComplexCholeskySolver]: Direct method for Hermitian positive-definite
///   matrices;
/// - [ComplexJacobiSolver]: Iterative method for diagonally dominant systems;
/// - [ComplexGaussSeidelSolver]: Iterative method, usually faster than Jacobi;
/// - [ComplexSORSolver]: Iterative method with relaxation factor.
///
/// ## Recommendations
///
/// - General-purpose solvers: Use [ComplexGaussianElimination] or
///   [ComplexLUSolver]
/// - For Hermitian positive-definite matrices: Use [ComplexCholeskySolver]
/// - For multiple systems with the same matrix: Use [ComplexLUSolver.solveFor]
/// - When all the values are real: Use the [SystemSolver] types (faster)
/// {@endtemplate}
abstract base class ComplexSystemSolver {
  /// {@macro complex_system_solver}
  ///
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro system_solver_parameters}
  new({
    required this.matrix,
    required this.knownValues,
    this.precision = 1.0e-10,
  }) {
    // Only square matrices are allowed.
    if (!matrix.isSquareMatrix) {
      throw const SystemSolverException('The matrix must be square');
    }

    // The vector of known values must match the size of the matrix.
    if (matrix.rowCount != knownValues.length) {
      throw const SystemSolverException(
        'The known values vector must have the '
        'same size as the matrix.',
      );
    }

    // NaN and infinite values would silently propagate to the solution.
    if (!matrix.flattenData.every(isFiniteComplex)) {
      throw const SystemSolverException(
        'The matrix must contain only finite values.',
      );
    }

    if (!knownValues.every(isFiniteComplex)) {
      throw const SystemSolverException(
        'The known values vector must contain only finite values.',
      );
    }

    // The precision must be a valid tolerance.
    if (!(precision.isFinite && precision >= 0)) {
      throw const SystemSolverException(
        'The precision must be a finite, non-negative number.',
      );
    }
  }

  /// {@macro system_solver_matrix}
  final ComplexMatrix matrix;

  /// {@macro system_solver_known_values}
  final List<Complex> knownValues;

  /// {@macro system_solver_precision}
  final double precision;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is ComplexSystemSolver) {
      if (knownValues.length != other.knownValues.length) {
        return false;
      }
      for (var i = 0; i < knownValues.length; ++i) {
        if (knownValues[i] != other.knownValues[i]) {
          return false;
        }
      }

      return runtimeType == other.runtimeType &&
          matrix == other.matrix &&
          precision == other.precision;
    } else {
      return false;
    }
  }

  @override
  int get hashCode =>
      Object.hash(matrix, precision, Object.hashAll(knownValues));

  @override
  String toString() => matrix.toString();

  /// {@macro system_solver_to_string_augmented}
  String toStringAugmented() {
    final buffer = StringBuffer();

    // Printing the augmented matrix in the following format:
    // [1, 2 | 3]
    // [4, 5 | 6]
    for (var i = 0; i < matrix.rowCount; ++i) {
      // Leading opening [
      buffer.write('[');

      for (var j = 0; j < matrix.columnCount; ++j) {
        buffer.write(matrix(i, j));

        // Adding a comma only between two values
        if (j < matrix.columnCount - 1) {
          buffer.write(', ');
        }
      }

      // Adding the known value associated to the current equation.
      buffer
        ..write(' | ')
        ..write(knownValues[i]);

      // Ending closing ]
      if (i < matrix.rowCount - 1) {
        buffer.writeln(']');
      } else {
        buffer.write(']');
      }
    }

    return buffer.toString();
  }

  /// {@macro system_solver_has_solution}
  bool hasSolution() => matrix.determinant() != const Complex.zero();

  /// {@macro system_solver_size}
  int get size => knownValues.length;

  /// {@macro system_solver_determinant}
  Complex determinant() => matrix.determinant();

  /// {@macro system_solver_solve}
  ///
  /// Example:
  /// ```dart
  /// final solver = ComplexGaussianElimination(
  ///   matrix: ComplexMatrix.fromData(
  ///     rows: 2,
  ///     columns: 2,
  ///     data: const [
  ///       [Complex(1, 1), Complex.fromReal(2)],
  ///       [Complex.i(), Complex(3, -1)],
  ///     ],
  ///   ),
  ///   knownValues: const [Complex(1, 3), Complex(1, 4)],
  /// );
  ///
  /// final solution = solver.solve();
  /// // Returns: [1, 1i] (approximately)
  /// ```
  List<Complex> solve();

  /// {@macro system_solver_residual_norm}
  double computeResidualNorm(List<Complex> solution) {
    if (solution.length != size) {
      throw const SystemSolverException(
        'The solution vector must have the same size as the matrix.',
      );
    }

    final a = matrix.flattenData;
    final n = size;
    // The norm only depends on the moduli of the residuals.
    final residuals = List<double>.generate(n, (i) {
      var residual = -knownValues[i];
      for (var j = 0; j < n; ++j) {
        residual += a[n * i + j] * solution[j];
      }

      return residual.abs();
    }, growable: false);

    // Scaling by the largest residual avoids overflow and underflow when
    // squaring (for example, residuals of about 1e200 or 1e-200).
    final scale = maxAbsValue(residuals);
    if (scale == 0 || !scale.isFinite) {
      return scale;
    }

    final squaredNorm = residuals.fold<double>(0, (sum, residual) {
      final scaled = residual / scale;
      return sum + scaled * scaled;
    });

    return scale * math.sqrt(squaredNorm);
  }

  /// {@macro system_solver_is_diagonally_dominant}
  static bool isDiagonallyDominant(ComplexMatrix matrix) {
    for (var i = 0; i < matrix.rowCount; ++i) {
      var rowSum = 0.0;
      final diagonalElement = matrix(i, i).abs();

      for (var j = 0; j < matrix.columnCount; ++j) {
        if (i != j) {
          rowSum += matrix(i, j).abs();
        }
      }

      if (diagonalElement < rowSum) {
        return false;
      }
    }
    return true;
  }
}
