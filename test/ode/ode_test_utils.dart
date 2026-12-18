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

/// The restricted three-body problem of a satellite moving around the Earth
/// and the Moon, with the variables `x`, `y` (the position) and `u`, `v` (the
/// velocity). With [arenstorfInitialValues], the solution is the periodic
/// Arenstorf orbit, whose period is [arenstorfPeriod]: the solution at the
/// end of a period is equal to the initial values. This is a classic test of
/// adaptive solvers, because the satellite moves very quickly near the Earth.
///
/// See E. Hairer, S. P. Norsett and G. Wanner, "Solving Ordinary Differential
/// Equations I", section II.0.
final List<String> arenstorfEquations = () {
  const mu = '0.012277471';
  const muPrime = '0.987722529';
  const d1 = '((x + $mu)^2 + y^2)^1.5';
  const d2 = '((x - $muPrime)^2 + y^2)^1.5';

  return [
    'u',
    'v',
    'x + 2*v - $muPrime*(x + $mu)/$d1 - $mu*(x - $muPrime)/$d2',
    'y - 2*u - $muPrime*y/$d1 - $mu*y/$d2',
  ];
}();

/// The variables of [arenstorfEquations].
const arenstorfVariables = ['x', 'y', 'u', 'v'];

/// The initial values of the Arenstorf orbit.
const arenstorfInitialValues = <double>[
  0.994,
  0,
  0,
  -2.00158510637908252240537862224,
];

/// The period of the Arenstorf orbit.
const arenstorfPeriod = 17.0652165601579625588917206249;

/// The Lorenz system with the classic parameters `sigma = 10`, `rho = 28` and
/// `beta = 8/3`, whose solutions are chaotic: two solutions that start very
/// close quickly become different, so it's only compared with a reference
/// solution on a short interval.
const lorenzEquations = ['10*(y - x)', 'x*(28 - z) - y', 'x*y - 8/3*z'];

/// The variables of [lorenzEquations].
const lorenzVariables = ['x', 'y', 'z'];

/// The stiff linear system `y' = A * y` with
///
/// ```none
/// A = | -500.5   499.5 |
///     |  499.5  -500.5 |
/// ```
///
/// whose eigenvalues are `-1` (with eigenvector `(1, 1)`) and `-1000` (with
/// eigenvector `(1, -1)`). From `(2, 0)`, the solution is
/// `exp(-t) * (1, 1) + exp(-1000 * t) * (1, -1)`.
const stiffLinearEquations = ['-500.5*a + 499.5*b', '499.5*a - 500.5*b'];

/// The variables of [stiffLinearEquations].
const stiffLinearVariables = ['a', 'b'];
