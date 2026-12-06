import 'dart:math' as math;

import 'package:equations/src/ode/utils/butcher_tableau.dart';

/// {@template embedded_butcher_tableau}
/// The coefficients of an embedded pair of explicit Runge-Kutta methods: two
/// methods that share the same slopes `k_1, ..., k_s` (so the same `a` and
/// `c` coefficients) but combine them with different weights.
///
/// The [tableau] contains the weights `b` of the solution used to continue
/// the integration, while [embeddedWeights] contains the weights `b*` of a
/// solution with a different order. Their difference
///
/// ```none
/// e = h * ((b_1 - b*_1) * k_1 + ... + (b_s - b*_s) * k_s)
/// ```
///
/// estimates the local error of the step without evaluating the function
/// again, and it's used to choose the size of the next step.
/// {@endtemplate}
final class EmbeddedButcherTableau {
  /// {@macro embedded_butcher_tableau}
  ///
  /// The [order] is the order of the weights of [tableau], and
  /// [embeddedOrder] is the order of [embeddedWeights], which must have the
  /// same length of the weights of [tableau].
  const new({
    required this.tableau,
    required this.embeddedWeights,
    required this.order,
    required this.embeddedOrder,
  });

  /// The Bogacki-Shampine 3(2) pair, which continues with the third-order
  /// solution.
  ///
  /// See P. Bogacki and L. F. Shampine, "A 3(2) pair of Runge-Kutta formulas",
  /// Applied Mathematics Letters 2 (4), 1989.
  static const bogackiShampine = EmbeddedButcherTableau(
    tableau: ButcherTableau(
      a: [
        [],
        [1 / 2],
        [0, 3 / 4],
        [2 / 9, 1 / 3, 4 / 9],
      ],
      b: [2 / 9, 1 / 3, 4 / 9, 0],
      c: [0, 1 / 2, 3 / 4, 1],
    ),
    embeddedWeights: [7 / 24, 1 / 4, 1 / 3, 1 / 8],
    order: 3,
    embeddedOrder: 2,
  );

  /// The Runge-Kutta-Fehlberg 4(5) pair, which continues with the
  /// fourth-order solution as in Fehlberg's original method.
  ///
  /// See E. Fehlberg, "Low-order classical Runge-Kutta formulas with stepsize
  /// control and their application to some heat transfer problems", NASA
  /// Technical Report R-315, 1969.
  static const rungeKuttaFehlberg = EmbeddedButcherTableau(
    tableau: ButcherTableau(
      a: [
        [],
        [1 / 4],
        [3 / 32, 9 / 32],
        [1932 / 2197, -7200 / 2197, 7296 / 2197],
        [439 / 216, -8, 3680 / 513, -845 / 4104],
        [-8 / 27, 2, -3544 / 2565, 1859 / 4104, -11 / 40],
      ],
      b: [25 / 216, 0, 1408 / 2565, 2197 / 4104, -1 / 5, 0],
      c: [0, 1 / 4, 3 / 8, 12 / 13, 1, 1 / 2],
    ),
    embeddedWeights: [
      16 / 135,
      0,
      6656 / 12825,
      28561 / 56430,
      -9 / 50,
      2 / 55,
    ],
    order: 4,
    embeddedOrder: 5,
  );

  /// The Dormand-Prince 5(4) pair, which continues with the fifth-order
  /// solution.
  ///
  /// See J. R. Dormand and P. J. Prince, "A family of embedded Runge-Kutta
  /// formulae", Journal of Computational and Applied Mathematics 6 (1), 1980.
  static const dormandPrince = EmbeddedButcherTableau(
    tableau: ButcherTableau(
      a: [
        [],
        [1 / 5],
        [3 / 40, 9 / 40],
        [44 / 45, -56 / 15, 32 / 9],
        [19372 / 6561, -25360 / 2187, 64448 / 6561, -212 / 729],
        [9017 / 3168, -355 / 33, 46732 / 5247, 49 / 176, -5103 / 18656],
        [35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84],
      ],
      b: [35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84, 0],
      c: [0, 1 / 5, 3 / 10, 4 / 5, 8 / 9, 1, 1],
    ),
    embeddedWeights: [
      5179 / 57600,
      0,
      7571 / 16695,
      393 / 640,
      -92097 / 339200,
      187 / 2100,
      1 / 40,
    ],
    order: 5,
    embeddedOrder: 4,
  );

  /// The method used to continue the integration.
  final ButcherTableau tableau;

  /// The weights `b*` of the embedded solution, used to estimate the error.
  final List<double> embeddedWeights;

  /// The order of the solution given by [tableau].
  final int order;

  /// The order of the solution given by [embeddedWeights].
  final int embeddedOrder;

  /// The order of the error estimate, which is the lower of [order] and
  /// [embeddedOrder]: the estimated error of a step of size `h` is
  /// proportional to `h^(errorOrder + 1)`.
  int get errorOrder => math.min(order, embeddedOrder);

  /// Whether the last slope of a step is equal to the first slope of the next
  /// step ("first same as last"). This happens when the last stage is
  /// evaluated at the end of the step (`c_s = 1`) and at the values computed
  /// by the step (the last row of `a` is equal to `b`), so the next step can
  /// reuse it instead of evaluating the function again.
  bool get firstSameAsLast {
    final lastRow = tableau.a.last;
    final weights = tableau.b;

    return tableau.c.last == 1 &&
        weights.last == 0 &&
        Iterable<int>.generate(
          lastRow.length,
        ).every((j) => lastRow[j] == weights[j]);
  }

  /// Returns the error estimate `e` of a step of size [stepSize], given its
  /// [slopes].
  List<double> errorEstimate({
    required List<List<double>> slopes,
    required double stepSize,
  }) => List<double>.generate(slopes.first.length, (k) {
    var sum = 0.0;
    for (var i = 0; i < embeddedWeights.length; ++i) {
      final weight = tableau.b[i] - embeddedWeights[i];
      if (weight != 0) {
        sum += weight * slopes[i][k];
      }
    }

    return stepSize * sum;
  });
}
