import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template complex_sor_solver}
/// Solves a system of linear equations with complex coefficients using the
/// Successive Over-Relaxation (SOR) iterative method. It's the complex version
/// of [SORSolver].
///
/// The relaxation factor `w` is a real number in the (0, 2) range:
///
/// - For `w = 1`: SOR reduces to the Gauss-Seidel method
/// - For `0 < w < 1`: Under-relaxation (slower convergence, more stable)
/// - For `1 < w < 2`: Over-relaxation (faster convergence when `w` is close to
///   the optimal value, slower when it's too large)
///
/// ## Convergence
///
/// The method is guaranteed to converge if the matrix is:
/// - Hermitian positive-definite, for any `w` in (0, 2), or
/// - Strictly diagonally dominant (comparing the moduli of the elements), for
///   `0 < w <= 1`
///
/// The elements on the main diagonal must not be zero, because every step
/// divides by them.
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
/// final solver = ComplexSORSolver(
///   matrix: ComplexMatrix.fromData(
///     rows: 2,
///     columns: 2,
///     data: const [
///       [Complex.fromReal(4), Complex(1, 1)],
///       [Complex(1, -1), Complex.fromReal(3)],
///     ],
///   ),
///   knownValues: const [Complex(3, 1), Complex(1, 2)],
///   w: 1.05,
/// );
///
/// final solution = solver.solve();
/// // Returns: [1, 1i] (approximately)
/// ```
/// {@endtemplate}
final class ComplexSORSolver extends ComplexSystemSolver {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro complex_sor_solver}
  ///
  /// {@macro sor_solver_parameters}
  new({
    required super.matrix,
    required super.knownValues,
    required this.w,
    List<Complex>? x0,
    super.precision,
    this.maxSteps = 1000,
  }) : x0 =
           x0 ??
           List<Complex>.filled(knownValues.length, const Complex.zero()) {
    if (!(w > 0 && w < 2)) {
      throw const SystemSolverException(
        'The relaxation factor w must be in the range (0, 2) for convergence.',
      );
    }

    validateIterativeSolver(
      matrix: matrix,
      x0: this.x0,
      maxSteps: maxSteps,
      zero: const Complex.zero(),
      isFinite: isFiniteComplex,
    );
  }

  /// {@macro sor_solver_w}
  final double w;

  /// {@macro iterative_solver_x0}
  final List<Complex> x0;

  /// {@macro iterative_solver_max_steps}
  final int maxSteps;

  /// Returns whether the matrix is (weakly) diagonally dominant.
  ///
  /// See [ComplexSystemSolver.isDiagonallyDominant]. Strict diagonal dominance
  /// guarantees that SOR converges when `0 < w <= 1`, but not for every value
  /// of [w].
  bool isDiagonallyDominant() =>
      ComplexSystemSolver.isDiagonallyDominant(matrix);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is ComplexSORSolver) {
      return super == other &&
          maxSteps == other.maxSteps &&
          w == other.w &&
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
    w,
    Object.hashAll(x0),
  );

  @override
  List<Complex> solve() => iterativeSolution(
    x0: x0,
    step: complexSorStep(matrix, knownValues, w),
    precision: precision,
    maxSteps: maxSteps,
    methodName: 'SOR method',
  );

  /// {@macro iterative_solver_solve_with_steps}
  ({List<List<Complex>> steps, bool converged}) solveWithSteps() =>
      iterativeSteps(
        x0: x0,
        step: complexSorStep(matrix, knownValues, w),
        precision: precision,
        maxSteps: maxSteps,
      );
}
