import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/jacobian.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';

/// Checks that [actual] has the same size as [expected] and that each entry is
/// equal to the expected one, up to [precision].
void expectMatrix(
  RealMatrix actual,
  List<List<double>> expected, {
  double precision = 1.0e-8,
}) {
  expect(actual.rowCount, equals(expected.length));
  expect(actual.columnCount, equals(expected.first.length));

  for (var i = 0; i < expected.length; i++) {
    for (var j = 0; j < expected[i].length; j++) {
      expect(
        actual(i, j),
        MoreOrLessEquals(expected[i][j], precision: precision),
        reason: 'Entry ($i, $j)',
      );
    }
  }
}

void main() {
  group('numericalJacobian', () {
    test('The Jacobian of a linear function is its matrix', () {
      // F(x, y, z) = A * (x, y, z) + b
      final jacobian = numericalJacobian(
        (p) => [
          2 * p[0] - p[1] + 3 * p[2] + 1,
          -p[0] + 4 * p[1] - 2,
          5 * p[2] - 7 * p[0] + p[1],
        ],
        [1.5, -2, 10],
      );

      expectMatrix(jacobian, [
        [2, -1, 3],
        [-1, 4, 0],
        [-7, 1, 5],
      ]);
    });

    test('Polynomial system', () {
      // F(x, y) = (x^2 + y^2 - 4, x - y), J = [[2x, 2y], [1, -1]]
      final jacobian = numericalJacobian(
        (p) => [p[0] * p[0] + p[1] * p[1] - 4, p[0] - p[1]],
        [1, 2],
      );

      expectMatrix(jacobian, [
        [2, 4],
        [1, -1],
      ]);
    });

    test('Transcendental system', () {
      // F(x, y, z) = (sin(x)*y, e^z*x, x*y*z)
      const x = 0.7;
      const y = -1.2;
      const z = 0.3;

      final jacobian = numericalJacobian(
        (p) => [
          math.sin(p[0]) * p[1],
          math.exp(p[2]) * p[0],
          p[0] * p[1] * p[2],
        ],
        [x, y, z],
      );

      expectMatrix(jacobian, [
        [math.cos(x) * y, math.sin(x), 0],
        [math.exp(z), 0, math.exp(z) * x],
        [y * z, x * z, x * y],
      ]);
    });

    test('More functions than variables', () {
      // F(x, y) = (x*y, x + y, x^2), J is 3x2
      final jacobian = numericalJacobian(
        (p) => [p[0] * p[1], p[0] + p[1], p[0] * p[0]],
        [3, 4],
      );

      expectMatrix(jacobian, [
        [4, 3],
        [1, 1],
        [6, 0],
      ]);
    });

    test('One function is a gradient row', () {
      // F(x, y, z) = x^2 + y*z, J = [2x, z, y]
      final jacobian = numericalJacobian(
        (p) => [p[0] * p[0] + p[1] * p[2]],
        [1, 2, 3],
      );

      expectMatrix(jacobian, [
        [2, 3, 2],
      ]);
    });

    test('One variable is the ordinary derivative', () {
      final jacobian = numericalJacobian(
        (p) => [math.pow(p[0], 3).toDouble()],
        [2],
      );

      expectMatrix(jacobian, [
        [12],
      ]);
    });

    test('The step size is relative to large values', () {
      // F(x, y) = (x^2, x*y) at x = 1e6: J = [[2e6, 0], [y, 1e6]]
      final jacobian = numericalJacobian(
        (p) => [p[0] * p[0], p[0] * p[1]],
        [1.0e6, 3],
      );

      // The relative error is about 1e-10 of the entry size
      expectMatrix(
        jacobian,
        [
          [2.0e6, 0],
          [3, 1.0e6],
        ],
        precision: 1.0e-3,
      );
    });

    test('Works with MultiExpressionParser functions', () {
      final parser = MultiExpressionParser(variables: ['x', 'y', 'z']);
      const functions = ['x^2 + y^2 + z^2 - 9', 'x*y - z', 'x + y^2 - 3'];

      final jacobian = numericalJacobian(
        (p) => functions.map((f) => parser.evaluateOn(f, p)).toList(),
        [1, 2, 3],
      );

      // J = [[2x, 2y, 2z], [y, x, -1], [1, 2y, 0]]
      expectMatrix(jacobian, [
        [2, 4, 6],
        [2, 1, -1],
        [1, 4, 0],
      ]);
    });

    test('The point is not modified', () {
      final point = [1.0, 2.0];
      final seen = <List<double>>[];

      numericalJacobian(
        (p) {
          seen.add(List.of(p));
          return [p[0] * p[1]];
        },
        point,
      );

      expect(point, orderedEquals([1.0, 2.0]));

      // Two evaluations per variable, each one moving a single coordinate
      expect(seen.length, equals(4));
      expect(seen[0][0], greaterThan(1));
      expect(seen[0][1], equals(2));
      expect(seen[1][0], lessThan(1));
      expect(seen[1][1], equals(2));
      expect(seen[2][0], equals(1));
      expect(seen[2][1], greaterThan(2));
      expect(seen[3][0], equals(1));
      expect(seen[3][1], lessThan(2));
    });

    test('Non-finite values are returned, not hidden', () {
      // sqrt(x) at x = 0 is evaluated at a negative x, which gives NaN
      final jacobian = numericalJacobian(
        (p) => [math.sqrt(p[0]), p[1]],
        [0, 1],
      );

      expect(jacobian(0, 0).isNaN, isTrue);
      expect(jacobian(1, 1), const MoreOrLessEquals(1, precision: 1.0e-8));
    });
  });
}
