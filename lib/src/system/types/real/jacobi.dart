import 'package:equations/equations.dart';
import 'package:equations/src/system/utils/solver_utils.dart';

/// {@template jacobi_solver}
/// Solves a system of linear equations using the Jacobi iterative method.
/// The given input matrix, representing the system of linear equations, must
/// be square.
///
/// At each step, every component of the solution is computed from the
/// components of the previous step only.
///
/// ## Convergence
///
/// The method is guaranteed to converge if the [matrix] `A` is strictly
/// diagonally dominant. This is a sufficient condition, not a necessary one:
/// the method may converge for other matrices too. Unlike the Gauss-Seidel
/// method, it may fail on symmetric positive-definite matrices that are not
/// diagonally dominant. The elements on the main diagonal must not be zero,
/// because every step divides by them.
///
/// The [solve] method stops when the largest change of a component between
/// two steps is at most `precision * max(1, m)`, where `m` is the largest
/// absolute value of a component. It throws a [SystemSolverException] if the
/// method diverges or doesn't converge within [maxSteps] steps.
///
/// ## Example
///
/// ```dart
/// final solver = JacobiSolver(
///   matrix: RealMatrix.fromData(
///     rows: 2,
///     columns: 2,
///     data: [[4, 1], [1, 3]], // Strictly diagonally dominant
///   ),
///   knownValues: [5, 4],
///   x0: [0, 0],
/// );
///
/// final solution = solver.solve();
/// // Returns: [1, 1] (approximately)
/// ```
/// {@endtemplate}
final class JacobiSolver extends SystemSolver {
  /// {@macro systems_constructor_intro}
  ///
  /// {@macro jacobi_solver}
  ///
  /// {@template iterative_solver_parameters}
  /// Parameters:
  ///   - [matrix] is the matrix containing the equations;
  ///   - [knownValues] is the vector with the known values;
  ///   - [x0] is the initial guess (defaults to the zero vector);
  ///   - [precision] determines how accurate the algorithm has to be (defaults
  ///     to `1.0e-10`);
  ///   - [maxSteps] is the maximum number of iterations (defaults to `1000`).
  ///
  /// Throws a [SystemSolverException] if:
  ///   - The matrix is not square, or
  ///   - The length of [knownValues] or [x0] doesn't match the matrix size, or
  ///   - The matrix, [knownValues] or [x0] contain NaN or infinite values, or
  ///   - The matrix has a zero on its main diagonal, or
  ///   - The [precision] is negative, NaN or infinite, or
  ///   - [maxSteps] is smaller than 1.
  /// {@endtemplate}
  new({
    required super.matrix,
    required super.knownValues,
    List<double>? x0,
    super.precision,
    this.maxSteps = 1000,
  }) : x0 = x0 ?? List<double>.filled(knownValues.length, 0) {
    validateIterativeSolver(
      matrix: matrix,
      x0: this.x0,
      maxSteps: maxSteps,
      zero: 0,
      isFinite: (value) => value.isFinite,
    );
  }

  /// {@template iterative_solver_x0}
  /// The initial vector `x`, needed to start the algorithm.
  /// {@endtemplate}
  final List<double> x0;

  /// {@template iterative_solver_max_steps}
  /// The maximum number of iterations to be made by the algorithm.
  ///
  /// If the algorithm doesn't converge within this number of iterations,
  /// [solve] throws a [SystemSolverException].
  /// {@endtemplate}
  final int maxSteps;

  /// Returns whether the matrix is (weakly) diagonally dominant.
  ///
  /// See [SystemSolver.isDiagonallyDominant]. Weak dominance alone doesn't
  /// guarantee that the Jacobi method converges, while strict dominance does.
  bool isDiagonallyDominant() => SystemSolver.isDiagonallyDominant(matrix);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is JacobiSolver) {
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
  List<double> solve() => iterativeSolution(
    x0: x0,
    step: jacobiStep(matrix, knownValues),
    precision: precision,
    maxSteps: maxSteps,
    methodName: 'Jacobi method',
  );

  /// {@template iterative_solver_solve_with_steps}
  /// Runs the same algorithm as [solve], but returns the values of `x` after
  /// each step:
  ///
  ///  - `steps` contains the vector computed by each step, in order. The
  ///    initial guess [x0] is not included. When the method converges, the last
  ///    vector is the solution returned by [solve];
  ///  - `converged` is `true` when the required [precision] was reached.
  ///
  /// Unlike [solve], this method doesn't throw when the algorithm diverges or
  /// doesn't converge within [maxSteps] steps: `converged` is `false` and
  /// `steps` contains the steps made so far. The step whose values are no
  /// longer finite, if any, is left out.
  /// {@endtemplate}
  ({List<List<double>> steps, bool converged}) solveWithSteps() =>
      iterativeSteps(
        x0: x0,
        step: jacobiStep(matrix, knownValues),
        precision: precision,
        maxSteps: maxSteps,
      );
}
