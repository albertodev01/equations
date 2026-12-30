import 'dart:math' as math;

import 'package:equations/equations.dart';

/// Utility methods shared by the [Algebraic] root-finding algorithms.
abstract final class AlgebraicUtils {
  /// The difference between 1 and the next representable double.
  static const epsilon = 2.220446049250313e-16;

  /// Refines the approximations [roots] of the roots of the polynomial whose
  /// [coefficients] are given (starting from the highest degree) with the
  /// Durand-Kerner (Weierstrass) iteration:
  ///
  ///   z_i <- z_i - P(z_i) / (a_0 * prod_{j != i} (z_i - z_j))
  ///
  /// where `a_0` is the leading coefficient, which must not be zero. There must
  /// be one approximation per root, and their order is preserved.
  ///
  /// When two approximations coincide, one of them is moved by
  /// `minGuessDistance * max(1, |z_i|)` so that the iteration can continue.
  ///
  /// The iteration stops when every correction is at most `precision * |z_i|`,
  /// or after [maxSteps] steps. When all the [coefficients] are real, the
  /// imaginary parts that are only due to rounding errors are then removed.
  ///
  /// The returned `converged` value is `false` when the iteration was stopped
  /// by [maxSteps]. In this case, the returned `roots` may not be accurate.
  static ({List<Complex> roots, bool converged}) durandKerner(
    List<Complex> coefficients,
    List<Complex> roots, {
    required double precision,
    required int maxSteps,
    required double minGuessDistance,
  }) {
    final n = roots.length;
    final leadingCoefficient = coefficients.first;
    const roundingTolerance = epsilon;

    final current = List<Complex>.of(roots, growable: false);
    var converged = false;

    for (var step = 0; step < maxSteps && !converged; ++step) {
      converged = true;

      for (var i = 0; i < n; ++i) {
        final z = current[i];

        // P(z) and the sum of the absolute values of its terms.
        var value = const Complex.zero();
        var size = 0.0;
        final magnitude = z.abs();
        for (final c in coefficients) {
          value = value * z + c;
          size = size * magnitude + c.abs();
        }

        if (size.isFinite && value.abs() <= roundingTolerance * size) {
          continue;
        }

        var denominator = const Complex.fromReal(1);
        for (var j = 0; j < n; ++j) {
          if (j != i) {
            denominator *= z - current[j];
          }
        }

        if (denominator.isZero ||
            !denominator.real.isFinite ||
            !denominator.imaginary.isFinite) {
          current[i] =
              z +
              Complex.fromPolar(
                r: minGuessDistance * math.max(1.0, magnitude),
                theta: i + 1.0,
              );
          converged = false;
          continue;
        }

        final correction = value / (leadingCoefficient * denominator);
        current[i] = z - correction;

        if (correction.abs() > precision * magnitude) {
          converged = false;
        }
      }
    }

    if (coefficients.every((c) => c.imaginary == 0)) {
      for (var i = 0; i < n; ++i) {
        final z = current[i];
        if (z.imaginary == 0) {
          continue;
        }

        // P(z) and P'(z) with Horner's method
        var value = const Complex.zero();
        var derivative = const Complex.zero();
        for (final c in coefficients) {
          derivative = derivative * z + value;
          value = value * z + c;
        }

        final real = Complex.fromReal(z.real);
        final realValue = coefficients.fold<Complex>(
          const Complex.zero(),
          (sum, c) => sum * real + c,
        );

        if (z.imaginary.abs() * derivative.abs() <= n * value.abs() &&
            realValue.abs() <= value.abs()) {
          current[i] = real;
        }
      }
    }

    return (roots: current, converged: converged);
  }

  /// The maximum number of steps used by [refineRoots]. The roots given by a
  /// closed-form formula usually stop changing after 1 or 2 steps.
  static const _refinementSteps = 10;

  /// The distance used by [refineRoots] to separate two equal roots, which are
  /// moved apart when they are not accurate.
  static const _minGuessDistance = 1.0e-6;

  /// Refines the [roots] given by a closed-form formula for the polynomial with
  /// the given [coefficients] (starting from the highest degree).
  ///
  /// When the roots have very different magnitudes, the rounding errors of the
  /// formula can be larger than the smallest roots. The formula is then a bad
  /// starting point: the iteration needs many steps or, when all the values are
  /// real but some roots are complex, it never converges. If the [roots] don't
  /// converge quickly, they are discarded and [GenericAlgebraic] solves the
  /// equation from its own starting points.
  static List<Complex> refineRoots(
    List<Complex> coefficients,
    List<Complex> roots,
  ) {
    final refined = durandKerner(
      coefficients,
      roots,
      precision: 4 * epsilon,
      maxSteps: _refinementSteps,
      minGuessDistance: _minGuessDistance,
    );

    return refined.converged
        ? refined.roots
        : GenericAlgebraic(coefficients: coefficients).solutions();
  }

  /// Returns the power of 2 that is closest to [value] (which must be positive
  /// and finite). Multiplying or dividing by a power of 2 is exact, unless the
  /// result overflows or underflows.
  ///
  /// The largest value returned is `2^1023`, because `2^1024` doesn't fit in a
  /// [double].
  static double powerOfTwo(double value) {
    final exponent = (math.log(value) / math.ln2).round();
    return math.pow(2.0, math.min(exponent, 1023)).toDouble();
  }

  /// Returns the power of 2 closest to the size of the roots of the monic
  /// polynomial `x^n + c_1 x^(n-1) + ... + c_n`, whose [coefficients] are
  /// `c_1, ..., c_n`. It's the largest of the `|c_k|^(1/k)` values, which is
  /// within a factor of 2n of the largest root (Fujiwara's bound), or 1 if all
  /// the coefficients are zero.
  static double rootScale(List<Complex> coefficients) {
    var bound = 0.0;
    for (var k = 1; k <= coefficients.length; ++k) {
      final size = coefficients[k - 1].abs();
      if (size > 0) {
        bound = math.max(bound, math.pow(size, 1 / k).toDouble());
      }
    }

    return bound > 0 && bound.isFinite ? powerOfTwo(bound) : 1;
  }

  /// Returns the coefficients `c_k / (t * s^k)` (with k = 0, 1, ..., n) of the
  /// polynomial `P(s*y) / (t * s^n)`, whose roots are the roots of `P(x)`
  /// divided by [s], where [coefficients] are the coefficients `c_0, ..., c_n`
  /// of `P(x)` and `t` is the power of 2 closest to `|c_0|`.
  ///
  /// When [s] is a power of 2, every division is exact (unless it underflows)
  /// and the arguments of the coefficients don't change.
  static List<Complex> scaleCoefficients(List<Complex> coefficients, double s) {
    final t = powerOfTwo(coefficients.first.abs());

    // Dividing k times by s, rather than once by s^k, avoids underflows when
    // c_k is large
    return coefficients.indexed
        .map(
          (e) => Iterable<int>.generate(e.$1).fold<Complex>(
            Complex(e.$2.real / t, e.$2.imaginary / t),
            (value, _) => Complex(value.real / s, value.imaginary / s),
          ),
        )
        .toList(growable: false);
  }

  /// When the roots have very different magnitudes, returns the index `k` such
  /// that the first `k` roots (the largest ones) are the roots of the
  /// polynomial with the coefficients from 0 to `k`, and the others are the
  /// roots of the polynomial with the coefficients from `k` onwards. Returns
  /// `null` when the roots can't be separated.
  static int? splitIndex(List<Complex> coefficients, double ratio) {
    double logSize(int from, int k) =>
        (math.log(coefficients[from + k].abs()) -
            math.log(coefficients[from].abs())) /
        k;

    var index = 0;
    var largest = double.negativeInfinity;
    for (var k = 1; k < coefficients.length; ++k) {
      final size = logSize(0, k);
      if (!coefficients[k].isZero && size >= largest) {
        largest = size;
        index = k;
      }
    }

    if (index == 0 || index == coefficients.length - 1) {
      return null;
    }

    var next = double.negativeInfinity;
    for (var k = 1; k < coefficients.length - index; ++k) {
      if (!coefficients[index + k].isZero) {
        next = math.max(next, logSize(index, k));
      }
    }

    return next - largest < math.log(ratio) ? index : null;
  }
}
