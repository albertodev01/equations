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
///   - The first approximation `B_0` is the Jacobian matrix at the initial
///   guess, approximated numerically with [evaluateJacobianOn]. Then, the
///   approximation is updated on each step with the "good" Broyden update
///
///   ```none
///   B_{n+1} = B_n + ((y - B_n * s) * s^T) / (s^T * s)
///   ```
///
///   where `s = x_{n+1} - x_n` and `y = F(x_{n+1}) - F(x_n)`. The update only
///   uses values that are already known, so it doesn't evaluate the functions.
///
///   - Evaluating the Jacobian matrix numerically requires `2n` evaluations of
///   the functions, where `n` is the number of equations. Because Broyden's
///   method avoids them, each step is cheaper than a step of [NewtonSystem],
///   but the convergence rate is superlinear rather than quadratic, so more
///   steps are usually needed.
///
///   - The step length `lambda` is chosen by a line search, as in
///   [NewtonSystem].
///
///   - The approximation is replaced by the Jacobian matrix evaluated at the
///   current point (a "restart") when it is singular, when the line search
///   fails along its direction, or when its step is small enough to stop the
///   algorithm. Because of this, the approximation never makes the method fail
///   or stop: it fails or stops only when [NewtonSystem] would.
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
///   - the functions evaluated at the initial guess are NaN or infinite, or
///   - the Jacobian matrix evaluated at a point contains NaN or infinite
///   values, or it is singular, or
///   - the line search can't find a step that reduces `||F||`, even after a
///   restart.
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
  NonLinearSystemResult solve() => iterativeSolve(this, broydenUpdates: true);
}
