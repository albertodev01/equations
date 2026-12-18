import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('Rosenbrock23', () {
    test('Smoke test', () {
      final OdeSolution(:times, :values, :evaluations) = Rosenbrock23(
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
        precision: 1e-3,
      );
    });

    test('Evaluations per step', () {
      final OdeSolution(:times, :values, :evaluations) = Rosenbrock23(
        equations: ['1'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        initialStepSize: 0.01,
      ).solve();

      expectValues(times, [0, 0.01, 0.06, 0.31, 1], precision: 1e-15);
      expectValues(values.last, [1], precision: 1e-15);
      expect(evaluations, equals(1 + 4 * 5));
    });

    test('The error decreases with the tolerance', () {
      var previousError = double.infinity;
      var previousSteps = 0;

      for (final tolerance in [1e-4, 1e-6, 1e-8]) {
        final OdeSolution(:times, :values) = Rosenbrock23(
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
          lessThan(previousError / 10),
          reason: 'Tolerance $tolerance',
        );
        expect(times.length, greaterThan(previousSteps));
        previousError = error;
        previousSteps = times.length;
      }
    });

    test('Needs few steps on stiff equations', () {
      final rosenbrock = Rosenbrock23(
        equations: ['-1000*(y - cos(t)) - sin(t)'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 10,
        relativeTolerance: 1e-3,
        absoluteTolerance: 1e-6,
      ).solve();
      final dormandPrince = DormandPrince(
        equations: ['-1000*(y - cos(t)) - sin(t)'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 10,
        relativeTolerance: 1e-3,
        absoluteTolerance: 1e-6,
      ).solve();

      expect(rosenbrock.times.length, lessThan(300));
      expect(dormandPrince.times.length, greaterThan(2000));
      expectValues(rosenbrock.values.last, [math.cos(10)], precision: 1e-3);
    });

    test("Robertson's chemical reactions", () {
      final OdeSolution(:times, :values) = Rosenbrock23(
        equations: [
          '-0.04*a + 10000*b*c',
          '0.04*a - 10000*b*c - 30000000*b^2',
          '30000000*b^2',
        ],
        variables: ['a', 'b', 'c'],
        initialValues: [1, 0, 0],
        start: 0,
        end: 40,
      ).solve();

      expect(times.length, lessThan(300));
      for (final [a, b, c] in values) {
        expect(a + b + c, const MoreOrLessEquals(1));
      }

      expectValues(values.last, [
        0.7158270687193587,
        9.185534764557e-6,
        0.2841637457458766,
      ], precision: 1e-6);
    });

    test('Van der Pol oscillator with a large damping', () {
      const equations = ['v', '1000*(1 - x^2)*v - x'];
      const variables = ['x', 'v'];

      expect(
        () => DormandPrince(
          equations: equations,
          variables: variables,
          initialValues: [2, 0],
          start: 0,
          end: 3000,
          relativeTolerance: 1e-4,
          absoluteTolerance: 1e-6,
        ).solve(),
        throwsA(isA<OdeException>()),
      );

      final OdeSolution(:times, :values) = Rosenbrock23(
        equations: equations,
        variables: variables,
        initialValues: [2, 0],
        start: 0,
        end: 3000,
        relativeTolerance: 1e-4,
        absoluteTolerance: 1e-6,
      ).solve();

      expect(times.last, equals(3000));
      expect(times.length, lessThan(2000));
      for (final [x, _] in values) {
        expect(x.abs(), lessThan(2.01));
      }
    });

    test('Integrates backwards', () {
      final OdeSolution(:times, :values) = Rosenbrock23(
        equations: ['y'],
        variables: ['y'],
        initialValues: [math.e],
        start: 1,
        end: 0,
      ).solve();

      expect(times.last, isZero);
      expectValues(values.last, [1], precision: 1e-4);
    });

    test('Throws when the solution has a singularity', () {
      expect(
        () => Rosenbrock23(
          equations: ['y^2'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 2,
        ).solve(),
        throwsA(isA<OdeException>()),
      );
    });

    test('Object comparison', () {
      Rosenbrock23 create({double relativeTolerance = 1e-6}) => Rosenbrock23(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        relativeTolerance: relativeTolerance,
      );

      expect(create(), equals(create()));
      expect(create().hashCode, equals(create().hashCode));
      expect(create(), isNot(create(relativeTolerance: 1e-3)));
      expect(
        create(),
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
      final solver = Rosenbrock23(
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
