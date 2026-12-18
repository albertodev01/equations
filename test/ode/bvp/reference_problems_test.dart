import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';

double _sinh(double x) => (math.exp(x) - math.exp(-x)) / 2;

/// Boundary value problems whose solutions are compared with SciPy (version
/// 1.13). The comments contain the Python code of the reference values.
void main() {
  group('ShootingMethod on reference problems', () {
    test("The example of SciPy's solve_bvp has two solutions", () {
      // y'' = -|y| with y(0) = 0 and y(4) = -2 is the example in the
      // documentation of solve_bvp. Its solutions are
      //
      //  - y = c * sin(t) up to t = pi, and -c * sinh(t - pi) after it, with
      //    c = 2 / sinh(4 - pi), which is positive and then negative;
      //  - y = -2 * sinh(t) / sinh(4), which is always negative.
      //
      // solve_bvp(fun, bc, linspace(0, 4, 5), guess) finds the first one,
      // y'(0) = 2.067145890260437 with its default tolerance, both with the
      // guess y = 0 and with the guess y = 3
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
      // y'' = t * y with y(0) = 1 and y(5) = 0, whose solution is a
      // combination of the Airy functions Ai and Bi:
      //
      // ai0, aip0, bi0, bip0 = airy(0)
      // ai5, _, bi5, _ = airy(5)
      // a, b = linalg.solve([[ai0, bi0], [ai5, bi5]], [1, 0])
      // a * aip0 + b * bip0, a * airy(2)[0] + b * airy(2)[2]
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
