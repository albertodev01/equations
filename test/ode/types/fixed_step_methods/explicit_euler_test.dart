import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('ExplicitEuler', () {
    test('Smoke test', () {
      // The harmonic oscillator x'' = -x, whose solution is x(t) = cos(t)
      final solver = ExplicitEuler(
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
      expect(evaluations, equals(100));
      expectValues(values.first, [1, 0]);
      expectValues(
        values.last,
        [math.cos(1), -math.sin(1)],
        precision: 1.0e-2,
      );
    });

    test("A single step of y' = y", () {
      // From y(0) = 1, a method of order p gives the Taylor polynomial of e
      final (:times, :values, :evaluations) = ExplicitEuler(
        equations: ['y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(times, orderedEquals([0, 1]));
      expect(evaluations, equals(1));
      expect(values.last.first, const MoreOrLessEquals(2, precision: 1e-15));
    });

    test("A single step of y' = t", () {
      // The exact solution from y(0) = 0 is t^2 / 2
      final (times: _, :values, evaluations: _) = ExplicitEuler(
        equations: ['t'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(values.last.first, const MoreOrLessEquals(0, precision: 1e-15));
    });

    test('Order of convergence', () {
      for (final order in observedOrders(ExplicitEuler.new)) {
        expect(order, const MoreOrLessEquals(1, precision: 0.15));
      }
    });

    test('Grows with large steps when the solution decays', () {
      // y' = -10 * y needs h < 0.2: with h = 0.25, |1 - 10h| = 1.5 > 1
      final (times: _, :values, evaluations: _) = ExplicitEuler(
        equations: ['-10*y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 2,
        steps: 8,
      ).solve();

      expect(values.last.first, MoreOrLessEquals(math.pow(-1.5, 8).toDouble()));
    });

    test('Object comparison', () {
      final solver = ExplicitEuler(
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
      expect(
        solver,
        isNot(
          Heun(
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
      final solver = ExplicitEuler(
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
