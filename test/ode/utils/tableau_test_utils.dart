import 'dart:math' as math;

import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';

/// Returns the full `s x s` matrix of the coefficients `a_ij` of [tableau],
/// with zeros on and above the diagonal.
List<List<double>> _fullMatrix(ButcherTableau tableau) => List.generate(
  tableau.stages,
  (i) => List.generate(
    tableau.stages,
    (j) => j < tableau.a[i].length ? tableau.a[i][j] : 0,
  ),
);

double _dot(List<double> u, List<double> v) =>
    Iterable.generate(u.length, (i) => u[i] * v[i]).fold(0, (a, b) => a + b);

List<double> _product(List<double> u, List<double> v) =>
    List.generate(u.length, (i) => u[i] * v[i]);

List<double> _power(List<double> u, int exponent) =>
    u.map((value) => math.pow(value, exponent).toDouble()).toList();

List<double> _times(List<List<double>> matrix, List<double> v) =>
    matrix.map((row) => _dot(row, v)).toList();

/// Returns the order conditions of [order] (exactly) for the weights [b] of
/// [tableau], as pairs of (left-hand side, expected value). Each condition
/// comes from a rooted tree with [order] nodes: its expected value is
/// `1 / gamma`, where `gamma` is the density of the tree. See Hairer, Norsett
/// and Wanner, "Solving Ordinary Differential Equations I", section II.2.
List<(double, double)> _orderConditions(
  ButcherTableau tableau,
  List<double> b,
  int order,
) {
  final a = _fullMatrix(tableau);
  final c = tableau.c;
  final ac = _times(a, c);
  final aac = _times(a, ac);

  return switch (order) {
    1 => [(b.fold(0, (x, y) => x + y), 1)],
    2 => [(_dot(b, c), 1 / 2)],
    3 => [
      (_dot(b, _power(c, 2)), 1 / 3),
      (_dot(b, ac), 1 / 6),
    ],
    4 => [
      (_dot(b, _power(c, 3)), 1 / 4),
      (_dot(b, _product(c, ac)), 1 / 8),
      (_dot(b, _times(a, _power(c, 2))), 1 / 12),
      (_dot(b, aac), 1 / 24),
    ],
    5 => [
      (_dot(b, _power(c, 4)), 1 / 5),
      (_dot(b, _product(_power(c, 2), ac)), 1 / 10),
      (_dot(b, _product(c, _times(a, _power(c, 2)))), 1 / 15),
      (_dot(b, _product(c, aac)), 1 / 30),
      (_dot(b, _product(ac, ac)), 1 / 20),
      (_dot(b, _times(a, _power(c, 3))), 1 / 20),
      (_dot(b, _times(a, _product(c, ac))), 1 / 40),
      (_dot(b, _times(a, _times(a, _power(c, 2)))), 1 / 60),
      (_dot(b, _times(a, aac)), 1 / 120),
    ],
    _ => throw ArgumentError.value(order, 'order', 'Must be from 1 to 5'),
  };
}

/// Checks that the weights [b] of [tableau] give a method of exactly the
/// given [order]: all the conditions up to [order] hold, and at least one
/// condition of the next order doesn't (when [order] is lower than 5).
void expectOrder(ButcherTableau tableau, List<double> b, int order) {
  for (var k = 1; k <= order; ++k) {
    for (final (actual, expected) in _orderConditions(tableau, b, k)) {
      expect(
        actual,
        MoreOrLessEquals(expected, precision: 1.0e-14),
        reason: 'Order $k condition',
      );
    }
  }

  // The conditions of order 6 (20 rooted trees) are not implemented, so the
  // check that the order is not higher is skipped for order 5
  if (order < 5) {
    expect(
      _orderConditions(
        tableau,
        b,
        order + 1,
      ).any((condition) => (condition.$1 - condition.$2).abs() > 1.0e-10),
      isTrue,
      reason: 'The method must not have order ${order + 1}',
    );
  }
}

/// Checks the structure of [tableau]: there's one row of [ButcherTableau.a]
/// per stage, the i-th row has `i` items and `c_i` is the sum of the i-th row.
void expectConsistent(ButcherTableau tableau) {
  expect(tableau.a.length, equals(tableau.stages));
  expect(tableau.c.length, equals(tableau.stages));

  for (var i = 0; i < tableau.stages; ++i) {
    expect(tableau.a[i].length, equals(i));
    expect(
      tableau.c[i],
      MoreOrLessEquals(
        tableau.a[i].fold(0, (x, y) => x + y),
        precision: 1.0e-15,
      ),
      reason: 'c_$i must be the sum of the row $i',
    );
  }
}
