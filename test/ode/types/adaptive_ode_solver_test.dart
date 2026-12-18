import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../ode_test_utils.dart';

void main() {
  group('AdaptiveOdeSolver', () {
    test('Default values', () {
      final solver = DormandPrince(
        equations: ['y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      expect(solver.relativeTolerance, equals(1.0e-6));
      expect(solver.absoluteTolerance, equals(1.0e-9));
      expect(solver.initialStepSize, isNull);
      expect(solver.maxSteps, equals(10000));
    });

    test('The times go from the start to the end', () {
      final OdeSolution(:times, :values) = BogackiShampine(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0.5,
        end: 3,
      ).solve();

      expect(times.first, equals(0.5));
      expect(times.last, equals(3));
      expect(values, hasLength(times.length));
      for (var i = 1; i < times.length; ++i) {
        expect(times[i], greaterThan(times[i - 1]));
      }
    });

    test('Integrates backwards when the end is smaller than the start', () {
      // y' = y with y(1) = e, so y(0) = 1
      final OdeSolution(:times, :values) = RungeKuttaFehlberg(
        equations: ['y'],
        variables: ['y'],
        initialValues: [math.e],
        start: 1,
        end: 0,
      ).solve();

      expect(times.first, equals(1));
      expect(times.last, equals(0));
      for (var i = 1; i < times.length; ++i) {
        expect(times[i], lessThan(times[i - 1]));
      }
      expectValues(values.last, [1], precision: 1e-5);
    });

    test('The derivatives are the equations at each time', () {
      final solvers = [
        BogackiShampine.new,
        RungeKuttaFehlberg.new,
        DormandPrince.new,
      ];

      for (final create in solvers) {
        final solver = create(
          equations: ['x - x*y', 'x*y - y'],
          variables: ['x', 'y'],
          initialValues: [2, 1],
          start: 0,
          end: 5,
        );
        final OdeSolution(:times, :values, :derivatives) = solver.solve();

        expect(derivatives, hasLength(times.length));
        for (var i = 0; i < times.length; ++i) {
          expectValues(
            derivatives[i],
            solver.evaluateOn(times[i], values[i]),
          );
        }
      }
    });

    test('Interpolates the solution between the times', () {
      // y' = -2 * t * y with y(0) = 1, so y = exp(-t^2)
      for (final (start, end) in [(0.0, 2.0), (2.0, 0.0)]) {
        final solution = DormandPrince(
          equations: ['-2*t*y'],
          variables: ['y'],
          initialValues: [math.exp(-start * start)],
          start: start,
          end: end,
        ).solve();

        for (var n = 1; n < 20; ++n) {
          final t = n * 0.1;
          expectValues(solution.evaluateAt(t), [
            math.exp(-t * t),
          ], precision: 1e-5);
        }
      }
    });

    test('Uses the initial step size', () {
      final OdeSolution(:times) = DormandPrince(
        equations: ['cos(t)'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        initialStepSize: 1e-3,
      ).solve();

      expect(times[1], equals(1e-3));
    });

    test('Throws when the solution has a singularity', () {
      expect(
        () => DormandPrince(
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
      DormandPrince solver({
        List<String> equations = const ['v', '-x'],
        List<String> variables = const ['x', 'v'],
        List<double> initialValues = const [1, 0],
        double start = 0,
        double end = 1,
        String timeVariable = 't',
        double relativeTolerance = 1e-6,
        double absoluteTolerance = 1e-9,
        double? initialStepSize,
        int maxSteps = 100,
      }) => DormandPrince(
        equations: equations,
        variables: variables,
        initialValues: initialValues,
        start: start,
        end: end,
        timeVariable: timeVariable,
        relativeTolerance: relativeTolerance,
        absoluteTolerance: absoluteTolerance,
        initialStepSize: initialStepSize,
        maxSteps: maxSteps,
      );

      final a = solver();
      final b = solver();

      expect(a, equals(b));
      expect(a == a, isTrue);
      expect(a.hashCode, equals(b.hashCode));
      expect(
        solver(initialStepSize: 0.1),
        equals(solver(initialStepSize: 0.1)),
      );

      expect(a, isNot(solver(equations: ['v', 'x'])));
      expect(a, isNot(solver(variables: ['v', 'x'])));
      expect(a, isNot(solver(initialValues: [1, 1])));
      expect(a, isNot(solver(start: -1)));
      expect(a, isNot(solver(end: 2)));
      expect(a, isNot(solver(timeVariable: 's')));
      expect(a, isNot(solver(relativeTolerance: 1e-5)));
      expect(a, isNot(solver(absoluteTolerance: 1e-8)));
      expect(a, isNot(solver(initialStepSize: 0.1)));
      expect(a, isNot(solver(maxSteps: 101)));
      expect(a.hashCode, isNot(solver(maxSteps: 101).hashCode));
      expect(a == Object(), isFalse);
    });
  });

  group('AdaptiveOdeSolver validation', () {
    void expectThrows({
      double relativeTolerance = 1e-6,
      double absoluteTolerance = 1e-9,
      double? initialStepSize,
      int maxSteps = 100,
    }) => expect(
      () => DormandPrince(
        equations: ['y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        relativeTolerance: relativeTolerance,
        absoluteTolerance: absoluteTolerance,
        initialStepSize: initialStepSize,
        maxSteps: maxSteps,
      ),
      throwsA(isA<OdeException>()),
    );

    const invalidValues = [0.0, -1.0, double.nan, double.infinity];

    test('The relative tolerance must be positive and finite', () {
      for (final value in invalidValues) {
        expectThrows(relativeTolerance: value);
      }
    });

    test('The absolute tolerance must be positive and finite', () {
      for (final value in invalidValues) {
        expectThrows(absoluteTolerance: value);
      }
    });

    test('The initial step size must be positive and finite', () {
      for (final value in invalidValues) {
        expectThrows(initialStepSize: value);
      }
    });

    test('The maximum number of steps must be positive', () {
      for (final value in [0, -1]) {
        expectThrows(maxSteps: value);
      }
    });
  });
}
