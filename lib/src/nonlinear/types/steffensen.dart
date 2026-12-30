import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear/utils/nonlinear_utils.dart';

/// {@template steffensen}
/// Implements Steffensen's method to find the roots of a given equation.
///
///   - The method has quadratic convergence rate when it converges to a simple
///   root, similar to [Newton]'s method, making it one of the fastest
///   root-finding algorithms.
///
///   - This method does **not** require the derivative `f'(x)` of the function.
///   Instead, it approximates the derivative using the formula
///   `g(x) = f(x + f(x)) / f(x) - 1`, so each step evaluates the function
///   twice.
///
///   - The method is extremely powerful but it's not guaranteed to converge to
///   a root of `f(x)`. Convergence depends on the choice of the initial guess
///   and the behavior of the function. The method may not converge if the
///   initial guess [x0] is too far from the solution, or if the function has
///   multiple roots or oscillates.
///
///   - The [solve] method throws a [NonlinearException] if:
///     - The approximated derivative `g(x)` is zero, infinite or NaN
///     - The function evaluated at a certain value is infinite or NaN
///
///   - Steffensen's method uses the iterative formula:
///     `x_{n+1} = x_n - f(x_n) / g(x_n)`
///
///   - The algorithm stops when the size of the last step `|x_{n+1} - x_n|` is
///   smaller than [tolerance] or when `f(x_n)` is exactly zero.
/// {@endtemplate}
final class Steffensen extends NonLinear {
  /// {@macro steffensen}
  const new({
    required super.function,
    required this.x0,
    super.tolerance = 1.0e-10,
    super.maxSteps = 30,
  });

  /// The initial guess x<sub>0</sub>.
  final double x0;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is Steffensen) {
      return runtimeType == other.runtimeType &&
          function == other.function &&
          tolerance == other.tolerance &&
          maxSteps == other.maxSteps &&
          x0 == other.x0;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(function, x0, tolerance, maxSteps);

  @override
  ({List<double> guesses, double convergence, double efficiency}) solve() {
    final search = _findRoot();
    return NonLinearUtils.resultOf(this, search.guesses);
  }

  @override
  ({
    List<double> guesses,
    double convergence,
    double efficiency,
    bool converged,
    double residual,
  })
  solveWithStatus() => NonLinearUtils.statusOf(this, _findRoot());

  /// Runs the algorithm. The function is shared by [solve] and
  /// [solveWithStatus].
  RootSearch _findRoot() {
    var diff = tolerance + 1;
    var n = 1;
    var x = x0;
    final guesses = <double>[];
    var converged = false;

    while ((diff >= tolerance) && (n <= maxSteps)) {
      final fx = evaluateOn(x);
      NonLinearUtils.checkFiniteValue(x, fx);

      // The exact root has been found. It is already the last guess, unless
      // it's the initial guess.
      if (fx == 0) {
        if (guesses.isEmpty) {
          guesses.add(x);
        }
        converged = true;
        break;
      }

      var gx = (evaluateOn(x + fx) / fx) - 1;

      // f(x) is so small that x + f(x) can't be told apart from x, so the
      // slope is estimated with a larger increment.
      if (x + fx == x) {
        gx = evaluateDerivativeOn(x);
      }

      // Check for division by zero or invalid values when using gx
      if ((gx == 0) || !gx.isFinite) {
        throw NonlinearException(
          "Couldn't compute the next iteration at x = $x. "
          'The value g(x) is not well defined',
        );
      }

      final delta = fx / gx;
      final previous = x;
      x -= delta;
      guesses.add(x);
      converged = NonLinearUtils.isNarrow(previous, x, tolerance);

      diff = delta.abs();
      ++n;
    }

    return (
      guesses: guesses,
      converged: converged && NonLinearUtils.isNearRoot(this, x),
    );
  }
}
