import 'dart:math' as math;

import 'package:equations/equations.dart';

/// The outcome of a root-finding algorithm: the `guesses` it generated, and
/// whether it stopped because it `converged` (rather than because it reached
/// the maximum number of steps).
typedef RootSearch = ({List<double> guesses, bool converged});

/// Utility methods shared by the [NonLinear] root-finding algorithms.
abstract final class NonLinearUtils {
  /// Builds the record returned by [NonLinear.solve] of the given [method] from
  /// the [guesses] it generated. The convergence and the efficiency are
  /// computed using the number of guesses as number of steps.
  static ({
    List<double> guesses,
    double convergence,
    double efficiency,
  })
  resultOf(NonLinear method, List<double> guesses) {
    return (
      guesses: guesses,
      convergence: method.convergence(guesses, guesses.length),
      efficiency: method.efficiency(guesses, guesses.length),
    );
  }

  /// Builds the record returned by [NonLinear.solveWithStatus] of the given
  /// [method] from the outcome of the [search].
  ///
  /// When the function is exactly zero at the last guess, the method has always
  /// converged. The loops of some algorithms don't evaluate the function at the
  /// guess of their last step, so they can't notice it.
  static ({
    List<double> guesses,
    double convergence,
    double efficiency,
    bool converged,
    double residual,
  })
  statusOf(NonLinear method, RootSearch search) {
    final (:guesses, :converged) = search;
    final residual = guesses.isEmpty
        ? double.nan
        : method.evaluateOn(guesses.last).abs();

    return (
      guesses: guesses,
      convergence: method.convergence(guesses, guesses.length),
      efficiency: method.efficiency(guesses, guesses.length),
      converged: converged || residual == 0,
      residual: residual,
    );
  }

  /// The machine epsilon of `double` values (`2^-52`).
  static const epsilon = 2.220446049250313e-16;

  /// Returns whether the interval between [a] and [b] (in any order) is
  /// narrower than [tolerance] plus `4 * epsilon` times the largest of `|a|`
  /// and `|b|`.
  static bool isNarrow(double a, double b, double tolerance) =>
      (b - a).abs() < tolerance + 4 * epsilon * math.max(a.abs(), b.abs());

  /// Throws a [NonlinearException] when [fx], the value of the function at
  /// [x], is NaN or infinite.
  static void checkFiniteValue(double x, double fx) {
    if (!fx.isFinite) {
      throw NonlinearException(
        "Couldn't evaluate f($x). "
        'The function value is ${fx.isNaN ? "NaN" : "infinite"}.',
      );
    }
  }

  /// Throws a [NonlinearException] when [fa] and [fb], the values of the
  /// function at [a] and [b], are not finite or when they have the same sign.
  /// Either value can be zero, which means that the root is one of the
  /// endpoints.
  ///
  /// The signs are compared instead of checking `fa * fb < 0` because the
  /// product can underflow to zero (or overflow) when the values are very small
  /// (or very large).
  static void checkBracket(double a, double fa, double b, double fb) {
    checkFiniteValue(a, fa);
    checkFiniteValue(b, fb);

    if (fa != 0 && fb != 0 && fa.sign == fb.sign) {
      throw NonlinearException(
        'The root is not bracketed in [$a, $b]. '
        'f(a) and f(b) must have opposite signs.',
      );
    }
  }

  /// Whether the Newton step at [x] is small too. A short step of a method that
  /// estimates the slope between two distant points doesn't imply that [x] is
  /// close to a root.
  static bool isNearRoot(NonLinear method, double x) {
    final fx = method.evaluateOn(x);
    if (fx == 0) {
      return true;
    }

    final step = (fx / method.evaluateDerivativeOn(x)).abs();
    return step <= math.sqrt(method.tolerance) * math.max(1, x.abs()) ||
        (!step.isFinite && fx.abs() < method.tolerance);
  }
}
