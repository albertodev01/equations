import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

void main() {
  group('Integrals', () {
    test('AdaptiveQuadrature agrees with the antiderivative', () {
      final functions =
          <(String, double Function(double x), double lower, double upper)>[
            ('x^3-2*x+1', (x) => x * x * x * x / 4 - x * x + x, -5, 5),
            ('sin(x)', (x) => -math.cos(x), -6, 6),
            ('e^x', math.exp, -5, 5),
            ('1/(1+x^2)', math.atan, -10, 10),
            ('ln(x)', (x) => x * math.log(x) - x, 0.1, 10),
            ('sqrt(x)', (x) => 2 / 3 * x * math.sqrt(x), 0, 10),
            ('abs(x)', (x) => x * x.abs() / 2, -3, 4),
            ('1/x', math.log, 0.01, 10),
            ('1e-200*cos(x)', (x) => 1e-200 * math.sin(x), -3, 3),
            ('1e200*cos(x)', (x) => 1e200 * math.sin(x), -3, 3),
            // Faster oscillations are in 'known_bugs_test.dart'
            ('cos(3*x)', (x) => math.sin(3 * x) / 3, -6, 6),
          ];
      final generator = Generator(1);

      for (final (function, antiderivative, lower, upper) in functions) {
        for (var i = 0; i < 40; ++i) {
          // The bounds are in any order
          final a = generator.uniform(lower, upper);
          final b = generator.uniform(lower, upper);
          final start = antiderivative(a);
          final end = antiderivative(b);
          final result = AdaptiveQuadrature(
            function: function,
            lowerBound: a,
            upperBound: b,
          ).integrate().result;

          expect(
            (result - (end - start)).abs() / math.max(start.abs(), end.abs()),
            lessThan(1e-9),
            reason: '$function on [$a, $b]',
          );
        }
      }
    });

    test('Rules are exact on polynomials up to their degree', () {
      final rules =
          <(int, NumericalIntegration Function(String, double, double))>[
            (
              1,
              (f, a, b) => TrapezoidalRule(
                function: f,
                lowerBound: a,
                upperBound: b,
                intervals: 1,
              ),
            ),
            (
              1,
              (f, a, b) => MidpointRule(
                function: f,
                lowerBound: a,
                upperBound: b,
                intervals: 1,
              ),
            ),
            (
              3,
              (f, a, b) => SimpsonRule(
                function: f,
                lowerBound: a,
                upperBound: b,
                intervals: 2,
              ),
            ),
            (
              5,
              (f, a, b) => BooleRule(
                function: f,
                lowerBound: a,
                upperBound: b,
                intervals: 4,
              ),
            ),
            for (var points = 1; points <= 5; ++points)
              (
                2 * points - 1,
                (f, a, b) => GaussLegendreRule(
                  function: f,
                  lowerBound: a,
                  upperBound: b,
                  intervals: 1,
                  points: points,
                ),
              ),
          ];
      final generator = Generator(2);

      for (final (degree, build) in rules) {
        for (var i = 0; i < 50; ++i) {
          final coefficients = List<int>.generate(
            degree + 1,
            (_) => generator.integer(-5, 5),
          );
          final function = coefficients.indexed
              .map((item) => '(${item.$2})*x^${item.$1}')
              .join('+');
          final a = generator.uniform(-2, 2);
          final b = generator.uniform(-2, 2);
          final expected = coefficients.indexed.fold<double>(0, (sum, item) {
            final power = item.$1 + 1;
            return sum +
                item.$2 * (math.pow(b, power) - math.pow(a, power)) / power;
          });

          final rule = build(function, a, b);
          expect(
            rule.integrate().result,
            closeTo(expected, 1e-10),
            reason: '${rule.runtimeType} (degree $degree): $rule',
          );
        }
      }
    });
  });

  group('Interpolation', () {
    test('All the polynomial methods agree on equally spaced nodes', () {
      final generator = Generator(3);
      for (var i = 0; i < 1000; ++i) {
        final n = generator.integer(2, 8);
        final start = generator.uniform(-5, 5);
        final step = generator.uniform(0.1, 2) * (generator.boolean() ? 1 : -1);
        final nodes = List<InterpolationNode>.generate(
          n,
          (k) => InterpolationNode(
            x: start + k * step,
            y: generator.uniform(-5, 5),
          ),
        );
        final x = start + generator.uniform(0, n - 1) * step;

        final polynomial = PolynomialInterpolation(nodes: nodes);
        final expected = polynomial.compute(x);
        final error = 1e-7 * math.max(1, expected.abs());

        expect(
          NewtonInterpolation(nodes: nodes).compute(x),
          closeTo(expected, error),
          reason: '$nodes at $x',
        );
        expect(
          NewtonInterpolation(
            nodes: nodes,
            forwardDifference: false,
          ).compute(x),
          closeTo(expected, error),
          reason: '$nodes at $x',
        );

        // The terms of the polynomial can be much larger than their sum, so
        // the rounding error is relative to them.
        final built = polynomial.buildPolynomial();
        final size = built.coefficients.fold<double>(
          0,
          (sum, value) => sum * x.abs() + value.abs(),
        );
        expect(
          built.realEvaluateOn(x).real,
          closeTo(expected, 1e-11 * math.max(1, size)),
          reason: '$nodes at $x',
        );
      }
    });

    test('Splines of monotonic nodes are monotonic', () {
      final generator = Generator(4);
      for (var i = 0; i < 500; ++i) {
        final sign = generator.boolean() ? 1 : -1;
        var x = generator.uniform(-5, 5);
        var y = generator.uniform(-5, 5);
        final nodes = List<InterpolationNode>.generate(
          generator.integer(2, 9),
          (_) {
            final node = InterpolationNode(x: x, y: y);
            x += generator.anyMagnitude(3).abs();
            // Some of the nodes have the same y value of the previous one
            if (generator.integer(0, 3) > 0) {
              y += sign * generator.anyMagnitude(3).abs();
            }
            return node;
          },
        );

        final spline = SplineInterpolation(nodes: nodes);
        final range = 1 + (nodes.last.y - nodes.first.y).abs();
        var previous = nodes.first.y;
        for (var k = 0; k < nodes.length - 1; ++k) {
          expect(spline.compute(nodes[k].x), equals(nodes[k].y));

          final width = nodes[k + 1].x - nodes[k].x;
          for (var step = 0; step <= 10; ++step) {
            final value = spline.compute(nodes[k].x + width * step / 10);
            expect(
              sign * (value - previous) / range,
              greaterThan(-1e-12),
              reason: '$nodes between ${nodes[k]} and ${nodes[k + 1]}',
            );
            previous = value;
          }
        }
      }
    });
  });
}
