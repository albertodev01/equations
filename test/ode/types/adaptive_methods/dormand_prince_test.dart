import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('DormandPrince', () {
    test('Smoke test', () {
      final OdeSolution(:times, :values, :evaluations) = DormandPrince(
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
      var previousSteps = 0;

      for (final tolerance in [1e-4, 1e-7, 1e-10]) {
        final OdeSolution(:times, :values) = DormandPrince(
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
      final OdeSolution(:times, :evaluations) = DormandPrince(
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

    test('Needs fewer steps than lower-order methods', () {
      int steps(AdaptiveOdeSolver solver) => solver.solve().times.length - 1;

      const equations = ['v', '-x'];
      const variables = ['x', 'v'];
      const initialValues = [1.0, 0.0];

      final dormandPrince = steps(
        DormandPrince(
          equations: equations,
          variables: variables,
          initialValues: initialValues,
          start: 0,
          end: 10,
          relativeTolerance: 1e-8,
        ),
      );
      final bogackiShampine = steps(
        BogackiShampine(
          equations: equations,
          variables: variables,
          initialValues: initialValues,
          start: 0,
          end: 10,
          relativeTolerance: 1e-8,
        ),
      );

      expect(dormandPrince * 5, lessThan(bogackiShampine));
    });

    test('Lotka-Volterra equations keep their conserved quantity', () {
      double conserved(List<double> point) =>
          point[0] - math.log(point[0]) + point[1] - math.log(point[1]);

      final OdeSolution(:values) = DormandPrince(
        equations: ['x - x*y', 'x*y - y'],
        variables: ['x', 'y'],
        initialValues: [2, 1],
        start: 0,
        end: 10,
        relativeTolerance: 1e-10,
        absoluteTolerance: 1e-12,
      ).solve();

      for (final point in values) {
        expect(
          conserved(point),
          MoreOrLessEquals(conserved(values.first), precision: 1e-8),
        );
      }
    });

    test('Needs many steps on stiff equations', () {
      final OdeSolution(:times, :values) = DormandPrince(
        equations: ['-1000*(y - cos(t))'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 10,
      ).solve();

      expect(times.length, greaterThan(2000));
      expectValues(values.last, [math.cos(10)], precision: 1e-2);
    });

    test('Object comparison', () {
      final solver = DormandPrince(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      expect(
        solver,
        equals(
          DormandPrince(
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
          RungeKuttaFehlberg(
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
      final solver = DormandPrince(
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
