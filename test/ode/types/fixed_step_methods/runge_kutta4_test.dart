import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('RungeKutta4', () {
    test('Smoke test', () {
      // The harmonic oscillator x'' = -x, whose solution is x(t) = cos(t)
      final solver = RungeKutta4(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 1,
      );

      final (:times, :values, :evaluations) = solver.solve();

      expect(solver.steps, equals(100));
      expect(times, hasLength(101));
      expect(values, hasLength(101));
      expect(evaluations, equals(400));
      expectValues(values.first, [1, 0]);
      expectValues(
        values.last,
        [math.cos(1), -math.sin(1)],
        precision: 1.0e-9,
      );
    });

    test("A single step of y' = y", () {
      // From y(0) = 1, a method of order p gives the Taylor polynomial of e
      final (:times, :values, :evaluations) = RungeKutta4(
        equations: ['y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(times, orderedEquals([0, 1]));
      expect(evaluations, equals(4));
      expect(
        values.last.first,
        const MoreOrLessEquals(
          1 + 1 + 1 / 2 + 1 / 6 + 1 / 24,
          precision: 1e-15,
        ),
      );
    });

    test("A single step of y' = t", () {
      // The exact solution from y(0) = 0 is t^2 / 2
      final (times: _, :values, evaluations: _) = RungeKutta4(
        equations: ['t'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(values.last.first, const MoreOrLessEquals(0.5, precision: 1e-15));
    });

    test('Order of convergence', () {
      for (final order in observedOrders(RungeKutta4.new)) {
        expect(order, const MoreOrLessEquals(4, precision: 0.15));
      }
    });

    test('Exact for polynomials of degree 3 that only depend on t', () {
      // The exact solution from y(0) = 0 is t^4 - t^2 + t
      final (times: _, :values, evaluations: _) = RungeKutta4(
        equations: ['4*t^3 - 2*t + 1'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 2,
        steps: 3,
      ).solve();

      expect(values.last.first, const MoreOrLessEquals(14, precision: 1e-13));
    });

    test('Examples in the documentation', () {
      final single = RungeKutta4(
        equations: ['2*x'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        steps: 10,
        timeVariable: 'x',
      ).solve();
      expectValues(single.values.last, [1]);

      final oscillator = RungeKutta4(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 1,
      ).solve();
      expectValues(
        oscillator.values.last,
        [math.cos(1), -math.sin(1)],
        precision: 1e-4,
      );
    });

    test('Lotka-Volterra equations keep their conserved quantity', () {
      // V(x, y) = x - log(x) + y - log(y) is constant along the solution
      double conserved(List<double> point) =>
          point[0] - math.log(point[0]) + point[1] - math.log(point[1]);

      final (times: _, :values, evaluations: _) = RungeKutta4(
        equations: ['x - x*y', 'x*y - y'],
        variables: ['x', 'y'],
        initialValues: [2, 1],
        start: 0,
        end: 10,
        steps: 1000,
      ).solve();

      for (final point in values) {
        expect(
          conserved(point),
          MoreOrLessEquals(conserved(values.first), precision: 1e-9),
        );
      }
    });

    test('Object comparison', () {
      final solver = RungeKutta4(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 10,
      );

      expect(
        solver,
        equals(
          RungeKutta4(
            equations: ['-y'],
            variables: ['y'],
            initialValues: [1],
            start: 0,
            end: 1,
            steps: 10,
          ),
        ),
      );
      expect(
        solver,
        isNot(
          ExplicitEuler(
            equations: ['-y'],
            variables: ['y'],
            initialValues: [1],
            start: 0,
            end: 1,
            steps: 10,
          ),
        ),
      );
    });

    test('Making sure that toString works properly', () {
      final solver = RungeKutta4(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      expect('$solver', equals('d(y)/dt = [-y]'));
    });
  });
}
