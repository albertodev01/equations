import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

void main() {
  group('ShootingMethod on reference problems', () {
    test("y'' = -|y| with y(0) = 0 and y(4) = -2 ", () {
      ShootingMethod create({List<double>? initialGuess}) => ShootingMethod(
        equations: ['v', '-abs(y)'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [-2, null],
        start: 0,
        end: 4,
        initialGuess: initialGuess,
      );

      final c = 2 / _sinh(4 - math.pi);
      final first = create().solve();
      expect(first.values.first.last, MoreOrLessEquals(c, precision: 1e-6));
      expect(
        first.evaluateAt(2).first,
        MoreOrLessEquals(c * math.sin(2), precision: 1e-6),
      );

      final second = create(initialGuess: [-0.1]).solve();
      expect(
        second.values.first.last,
        MoreOrLessEquals(-2 / _sinh(4), precision: 1e-8),
      );
      expect(
        second.evaluateAt(2).first,
        MoreOrLessEquals(-2 * _sinh(2) / _sinh(4), precision: 1e-8),
      );
    });

    test("Airy's equation", () {
      final solution = ShootingMethod(
        equations: ['v', 't*y'],
        variables: ['y', 'v'],
        startValues: [1, null],
        endValues: [0, null],
        start: 0,
        end: 5,
      ).solve();

      expect(
        solution.values.first.last,
        const MoreOrLessEquals(-0.7290115488988976, precision: 1e-8),
      );
      expect(
        solution.evaluateAt(2).first,
        const MoreOrLessEquals(0.09836855644866, precision: 1e-8),
      );
    });
  });
}
