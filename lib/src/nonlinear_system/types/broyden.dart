import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';

/// {@template broyden}
/// Implements Broyden's method to solve a system of nonlinear equations
/// `F(x) = 0`. It is a quasi-Newton method: it works like [NewtonSystem] but it
/// doesn't evaluate the Jacobian matrix on each step.
///
///   - On each step, the method solves the linear system `B_n * d = -F(x_n)`
///   where `B_n` is an approximation of the Jacobian matrix of `F`, and then
///   moves along the direction `d`: `x_{n+1} = x_n + lambda * d`.
///
///   - Evaluating the Jacobian matrix numerically requires `2n` evaluations of
///   the functions, where `n` is the number of equations. Because Broyden's
///   method avoids them, each step is cheaper than a step of [NewtonSystem],
///   but the convergence rate is superlinear rather than quadratic, so more
///   steps are usually needed.
///
///   - The method is not guaranteed to converge to a solution. Convergence
///   depends on the choice of the initial guess and on the behavior of the
///   functions.
///
///   - The algorithm stops (and the result is marked as converged) when the
///   Euclidean norm of `F` is smaller than or equal to [tolerance], or when the
///   Euclidean norm of the direction `d` (computed with the actual Jacobian
///   matrix) is smaller than or equal to `tolerance * max(1, ||x||)`.
///
/// The [solve] method throws a [NonlinearSystemException] if:
///   - the functions evaluated at the initial guess are NaN or infinite;
///   - the Jacobian matrix evaluated at a point contains NaN or infinite
///   values, or it is singular;
///   - the line search can't find a step that reduces `||F||`.
/// {@endtemplate}
final class Broyden extends NonLinearSystem {
  /// {@macro broyden}
  ///
  /// {@macro nonlinear_system}
  new({
    required super.functions,
    required super.variables,
    required super.initialGuess,
    super.tolerance = 1.0e-10,
    super.maxSteps = 100,
  });

  @override
  NonLinearSystemResult solve() {
    return NonLinearSystemUtils.iterativeSolve(
      this,
      broydenUpdates: true,
    );
  }
}
