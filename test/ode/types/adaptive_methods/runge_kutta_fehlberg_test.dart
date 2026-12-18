import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../ode_test_utils.dart';

void main() {
  group('RungeKuttaFehlberg', () {
    test('Smoke test', () {
      // The harmonic oscillator x'' = -x, whose solution is x(t) = cos(t)
      final OdeSolution(:times, :values, :evaluations) = RungeKuttaFehlberg(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 20,
      ).solve();

      expect(times.first, isZero);
      expect(times.last, equals(20));
      expect(evaluations, greaterThan(times.length));
      expectValues(
        values.last,
        [math.cos(20), -math.sin(20)],
        precision: 1e-4,
      );
    });

    test('The error decreases with the tolerance', () {
      // The solution of y' = -2 * t * y with y(0) = 1 is exp(-t^2)
      var previousSteps = 0;

      for (final tolerance in [1e-4, 1e-7, 1e-10]) {
        final OdeSolution(:times, :values) = RungeKuttaFehlberg(
          equations: ['-2*t*y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 2,
          relativeTolerance: tolerance,
          absoluteTolerance: tolerance * 1e-3,
        ).solve();

        final error = (values.last.first - math.exp(-4)).abs() / math.exp(-4);
        expect(
          error,
          lessThan(100 * tolerance),
          reason: 'Tolerance $tolerance',
        );
        expect(times.length, greaterThan(previousSteps));
        previousSteps = times.length;
      }
    });

    test('Evaluations per step', () {
      // The error of y' = 1 is zero, so no step is rejected: the steps are
      // 0.01, 0.05, 0.25 and then the remaining 0.69
      final OdeSolution(:times, :evaluations) = RungeKuttaFehlberg(
        equations: ['1'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        initialStepSize: 0.01,
      ).solve();

      expect(times, hasLength(5));
      expect(evaluations, equals(1 + 4 * 6));
    });

    test('Object comparison', () {
      final solver = RungeKuttaFehlberg(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      expect(
        solver,
        equals(
          RungeKuttaFehlberg(
            equations: ['-y'],
            variables: ['y'],
            initialValues: [1],
            start: 0,
            end: 1,
          ),
        ),
      );
      expect(
        solver,
        isNot(
          DormandPrince(
            equations: ['-y'],
            variables: ['y'],
            initialValues: [1],
            start: 0,
            end: 1,
          ),
        ),
      );
    });

    test('Making sure that toString works properly', () {
      final solver = RungeKuttaFehlberg(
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
