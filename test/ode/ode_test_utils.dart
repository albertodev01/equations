import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';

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

const arenstorfVariables = ['x', 'y', 'u', 'v'];

const arenstorfInitialValues = <double>[
  0.994,
  0,
  0,
  -2.00158510637908252240537862224,
];

const arenstorfPeriod = 17.0652165601579625588917206249;

const lorenzEquations = ['10*(y - x)', 'x*(28 - z) - y', 'x*y - 8/3*z'];

const lorenzVariables = ['x', 'y', 'z'];

const stiffLinearEquations = ['-500.5*a + 499.5*b', '499.5*a - 500.5*b'];

const stiffLinearVariables = ['a', 'b'];
