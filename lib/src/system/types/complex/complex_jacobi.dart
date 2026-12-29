import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_jacobi_solver}
/// Solves a system of linear equations with complex coefficients using the
/// Jacobi iterative method. It's the complex version of [JacobiSolver].
///
/// At each step, every component of the solution is computed from the
/// components of the previous step only.
///
/// ## Convergence
///
/// The method is guaranteed to converge if the [matrix] `A` is strictly
/// diagonally dominant, comparing the moduli of the elements. This is a
/// sufficient condition, not a necessary one. Unlike the Gauss-Seidel method,
/// it may fail on Hermitian positive-definite matrices that are not diagonally
/// dominant. The elements on the main diagonal must not be zero, because every
/// step divides by them.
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
/// final solver = ComplexJacobiSolver(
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
final class ComplexJacobiSolver extends ComplexSystemSolver {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_jacobi_solver}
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
           List<Complex>.filled(
             knownValues.length,
             const Complex.zero(),
           ) {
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

  /// Returns whether the matrix is (weakly) diagonally dominant.
  ///
  /// See [ComplexSystemSolver.isDiagonallyDominant]. Weak dominance
  /// alone doesn't guarantee that the Jacobi method converges, while strict
  /// dominance does.
  bool isDiagonallyDominant() =>
      ComplexSystemSolver.isDiagonallyDominant(matrix);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is ComplexJacobiSolver) {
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

  @override
  List<Complex> solve() => iterativeSolution(
    x0: x0,
    step: complexJacobiStep(matrix, knownValues),
    precision: precision,
    maxSteps: maxSteps,
    methodName: 'Jacobi method',
  );

  /// {@macro iterative_solver_solve_with_steps}
  ({List<List<Complex>> steps, bool converged}) solveWithSteps() =>
      iterativeSteps(
        x0: x0,
        step: complexJacobiStep(matrix, knownValues),
        precision: precision,
        maxSteps: maxSteps,
      );
}
