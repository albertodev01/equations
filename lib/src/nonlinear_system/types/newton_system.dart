import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';

/// {@template newton_system}
/// Implements Newton's method (also known as the Newton-Raphson method) to
/// solve a system of nonlinear equations `F(x) = 0`.
///
///   - On each step, the method solves the linear system `J(x_n) * d = -F(x_n)`
///   where `J` is the Jacobian matrix of `F`, and then moves along the
///   direction `d`: `x_{n+1} = x_n + lambda * d`.
///
///   - The Jacobian matrix doesn't have to be given: it's approximated
///   numerically with [evaluateJacobianOn].
///
///   - The step length `lambda` is chosen by a line search. The full step
///   (`lambda = 1`) is always tried first and it is accepted when it reduces
///   `||F||` enough. Otherwise, shorter steps are tried. This makes the method
///   converge from initial guesses for which the plain Newton's method
///   diverges (for example, `atan(x) = 0` with `x_0 = 2`).
///
///   - Close to a solution where the Jacobian matrix is not singular, the full
///   step is always accepted and the method has a quadratic convergence rate.
///
///   - The method is not guaranteed to converge to a solution. Convergence
///   depends on the choice of the initial guess and on the behavior of the
///   functions. In particular, the line search can stop at a point that is not
///   a solution but where `||F||` cannot be reduced anymore (a local minimum
///   of `||F||`).
///
///   - The algorithm stops (and the result is marked as converged) when the
///   Euclidean norm of `F` is smaller than or equal to [tolerance], or when the
///   Euclidean norm of the direction `d` is smaller than or equal to
///   `tolerance * max(1, ||x||)`. The second condition stops the method when
///   `x` can't be improved anymore, even if rounding errors keep `||F||`
///   larger than [tolerance] (for example, when the functions have very large
///   values).
///
/// The [solve] method throws a [NonlinearSystemException] if:
///   - the functions evaluated at the initial guess are NaN or infinite, or
///   - the Jacobian matrix contains NaN or infinite values, or it is singular,
///   or
///   - the line search can't find a step that reduces `||F||`.
/// {@endtemplate}
final class NewtonSystem extends NonLinearSystem {
  /// {@macro newton_system}
  ///
  /// {@macro nonlinear_system}
  new({
    required super.functions,
    required super.variables,
    required super.initialGuess,
    super.tolerance = 1.0e-10,
    super.maxSteps = 50,
  });

  @override
  NonLinearSystemResult solve() => iterativeSolve(this, broydenUpdates: false);
}
