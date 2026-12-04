import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';

/// Checks that [actual] is equal to [expected], item by item, up to
/// [precision].
void expectValues(
  List<double> actual,
  List<double> expected, {
  double precision = 1.0e-12,
}) {
  expect(actual.length, equals(expected.length));

  for (var i = 0; i < expected.length; i++) {
    expect(
      actual[i],
      MoreOrLessEquals(expected[i], precision: precision),
      reason: 'Item $i',
    );
  }
}

/// Returns the observed orders of convergence of the solvers created by
/// [create] on `y' = -2 * t * y` with `y(0) = 1`, from `t = 0` to `t = 1`. The
/// exact solution is `exp(-t^2)`, so `y(1) = 1 / e`.
///
/// The error is computed with 10, 20, 40 and 80 steps: each value of the
/// returned list is `log2(e_n / e_2n)`, which tends to the order of the
/// method. The equation depends on `t`, so the order is only correct when the
/// method evaluates the slopes at the right times.
List<double> observedOrders(
  OdeSolver Function({
    required List<String> equations,
    required List<String> variables,
    required List<double> initialValues,
    required double start,
    required double end,
    required int steps,
  })
  create,
) {
  final errors = [10, 20, 40, 80].map((steps) {
    final result = create(
      equations: ['-2*t*y'],
      variables: ['y'],
      initialValues: [1],
      start: 0,
      end: 1,
      steps: steps,
    ).solve();

    return (result.values.last.first - math.exp(-1)).abs();
  }).toList();

  return List.generate(
    errors.length - 1,
    (i) => math.log(errors[i] / errors[i + 1]) / math.ln2,
  );
}
