import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('MidpointMethod', () {
    test('Smoke test', () {
      // The harmonic oscillator x'' = -x, whose solution is x(t) = cos(t)
      final solver = MidpointMethod(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 1,
      );

      final OdeSolution(:times, :values, :evaluations) = solver.solve();

      expect(solver.steps, equals(100));
      expect(times, hasLength(101));
      expect(values, hasLength(101));
      expect(evaluations, equals(2 * 100 + 1));
      expectValues(values.first, [1, 0]);
      expectValues(
        values.last,
        [math.cos(1), -math.sin(1)],
        precision: 1.0e-4,
      );
    });

    test("A single step of y' = y", () {
      // From y(0) = 1, a method of order p gives the Taylor polynomial of e
      final OdeSolution(:times, :values, :evaluations) = MidpointMethod(
        equations: ['y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(times, orderedEquals([0, 1]));
      expect(evaluations, equals(2 + 1));
      expect(values.last.first, const MoreOrLessEquals(2.5, precision: 1e-15));
    });

    test("A single step of y' = t", () {
      // The exact solution from y(0) = 0 is t^2 / 2
      final OdeSolution(:values) = MidpointMethod(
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
      for (final order in observedOrders(MidpointMethod.new)) {
        expect(order, const MoreOrLessEquals(2, precision: 0.15));
      }
    });

    test('Object comparison', () {
      final solver = MidpointMethod(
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
          MidpointMethod(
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
      final solver = MidpointMethod(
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
