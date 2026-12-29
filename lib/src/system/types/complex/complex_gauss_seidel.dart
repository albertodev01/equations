import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_gauss_seidel_solver}
/// Solves a system of linear equations with complex coefficients using the
/// Gauss-Seidel iterative method. It's the complex version of
/// [GaussSeidelSolver].
///
/// Each step uses the most recently computed values immediately, which
/// typically leads to faster convergence than the Jacobi method. It's
/// equivalent to the [ComplexSORSolver] with relaxation factor `w = 1`.
///
/// ## Convergence
///
/// The method is guaranteed to converge if the matrix is:
/// - Strictly diagonally dominant (comparing the moduli of the elements), or
/// - Hermitian positive-definite
///
/// For other matrices, convergence is not guaranteed but may still occur. The
/// elements on the main diagonal must not be zero, because every step divides
/// by them.
///
/// The [solve] method stops when the largest change of a component between two
/// steps is at most `precision * max(1, m)`, where `m` is the largest modulus
/// of a component. It throws a [SystemSolverException] if the method diverges
/// or doesn't converge within [maxSteps] steps. Use [solveWithSteps] to get the
/// values after each step.
///
/// ## Example
///
/// ```dart
/// final solver = ComplexGaussSeidelSolver(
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
final class ComplexGaussSeidelSolver extends ComplexSystemSolver {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_gauss_seidel_solver}
  ///
  /// {@macro iterative_solver_parameters}
  new({
    required super.matrix,
    required super.knownValues,
    List<Complex>? x0,
    super.precision,
    this.maxSteps = 1000,
  }) : x0 =
           x0 ??
           List<Complex>.filled(knownValues.length, const Complex.zero()) {
    validateIterativeSolver(
      matrix: matrix,
      x0: this.x0,
      maxSteps: maxSteps,
      zero: const Complex.zero(),
      isFinite: isFiniteComplex,
    );
  }

  /// {@macro iterative_solver_x0}
  final List<Complex> x0;

  /// {@macro iterative_solver_max_steps}
  final int maxSteps;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is ComplexGaussSeidelSolver) {
      return super == other &&
          maxSteps == other.maxSteps &&
          sameValues(x0, other.x0);
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    matrix,
    Object.hashAll(knownValues),
    precision,
    maxSteps,
    Object.hashAll(x0),
  );

  // When 'w = 1', the SOR method simplifies to the Gauss-Seidel method.
  @override
  List<Complex> solve() => iterativeSolution(
    x0: x0,
    step: complexSorStep(matrix, knownValues, 1),
    precision: precision,
    maxSteps: maxSteps,
    methodName: 'Gauss-Seidel method',
  );

  /// {@macro iterative_solver_solve_with_steps}
  ({List<List<Complex>> steps, bool converged}) solveWithSteps() =>
      iterativeSteps(
        x0: x0,
        step: complexSorStep(matrix, knownValues, 1),
        precision: precision,
        maxSteps: maxSteps,
      );
}
