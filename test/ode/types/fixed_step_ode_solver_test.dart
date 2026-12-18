import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';
import '../ode_test_utils.dart';

void main() {
  group('FixedStepOdeSolver', () {
    test('The times are equally spaced and the last one is the end', () {
      final OdeSolution(:times, :values) = RungeKutta4(
        equations: ['1'],
        variables: ['y'],
        initialValues: [0],
        start: 0.1,
        end: 0.7,
        steps: 3,
      ).solve();

      expect(times, hasLength(4));
      expect(times.first, equals(0.1));
      expect(times.last, equals(0.7));
      expect(times[1], const MoreOrLessEquals(0.3, precision: 1e-15));
      expect(times[2], const MoreOrLessEquals(0.5, precision: 1e-15));

      // y' = 1, so y = t - 0.1
      for (var i = 0; i < times.length; ++i) {
        expectValues(values[i], [times[i] - 0.1], precision: 1e-15);
      }
    });

    test('Integrates backwards when the end is smaller than the start', () {
      // y' = y with y(1) = e, so y(0) = 1
      final OdeSolution(:times, :values) = RungeKutta4(
        equations: ['y'],
        variables: ['y'],
        initialValues: [math.e],
        start: 1,
        end: 0,
        steps: 50,
      ).solve();

      expect(times.first, equals(1));
      expect(times.last, equals(0));
      expect(times[1], lessThan(times[0]));
      expectValues(values.last, [1], precision: 1e-8);
    });

    test('The derivatives are the equations at each time', () {
      final solver = RungeKutta4(
        equations: ['x - x*y', 'x*y - y'],
        variables: ['x', 'y'],
        initialValues: [2, 1],
        start: 0,
        end: 2,
        steps: 20,
      );
      final OdeSolution(:times, :values, :derivatives) = solver.solve();

      expect(derivatives, hasLength(times.length));
      for (var i = 0; i < times.length; ++i) {
        expectValues(derivatives[i], solver.evaluateOn(times[i], values[i]));
      }
    });

    test('Interpolates the solution between the times', () {
      // x' = v and v' = -x, so x = cos(t) and v = -sin(t)
      final solution = RungeKutta4(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 1,
        steps: 20,
      ).solve();

      for (final t in [0.01, 0.33, 0.5, 0.71, 0.99]) {
        expectValues(solution.evaluateAt(t), [
          math.cos(t),
          -math.sin(t),
        ], precision: 1e-7);
      }
    });

    test('Throws when the solution is not finite', () {
      // sqrt(1 - t) is not defined after t = 1
      expect(
        () => RungeKutta4(
          equations: ['sqrt(1 - t)'],
          variables: ['y'],
          initialValues: [0],
          start: 0,
          end: 2,
          steps: 4,
        ).solve(),
        throwsA(isA<OdeException>()),
      );

      // The solution of y' = y^2 overflows
      expect(
        () => ExplicitEuler(
          equations: ['y^2'],
          variables: ['y'],
          initialValues: [1e200],
          start: 0,
          end: 1,
          steps: 1,
        ).solve(),
        throwsA(isA<OdeException>()),
      );
    });

    test('The number of steps must be positive', () {
      for (final steps in [0, -1]) {
        expect(
          () => Heun(
            equations: ['y'],
            variables: ['y'],
            initialValues: [1],
            start: 0,
            end: 1,
            steps: steps,
          ),
          throwsA(isA<OdeException>()),
        );
      }
    });

    test('Object comparison', () {
      MidpointMethod solver({
        List<String> equations = const ['v', '-x'],
        List<String> variables = const ['x', 'v'],
        List<double> initialValues = const [1, 0],
        double start = 0,
        double end = 1,
        String timeVariable = 't',
        int steps = 10,
      }) => MidpointMethod(
        equations: equations,
        variables: variables,
        initialValues: initialValues,
        start: start,
        end: end,
        timeVariable: timeVariable,
        steps: steps,
      );

      final a = solver();
      final b = solver();

      expect(a, equals(b));
      expect(a == a, isTrue);
      expect(a.hashCode, equals(b.hashCode));

      expect(a, isNot(solver(equations: ['v', 'x'])));
      expect(a, isNot(solver(variables: ['v', 'x'])));
      expect(a, isNot(solver(initialValues: [1, 1])));
      expect(a, isNot(solver(start: -1)));
      expect(a, isNot(solver(end: 2)));
      expect(a, isNot(solver(timeVariable: 's')));
      expect(a, isNot(solver(steps: 11)));
      expect(a.hashCode, isNot(solver(steps: 11).hashCode));
      expect(a == Object(), isFalse);
    });
  });
}
