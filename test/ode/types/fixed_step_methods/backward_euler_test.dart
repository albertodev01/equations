import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

void main() {
  group('BackwardEuler', () {
    test('Smoke test', () {
      final solver = BackwardEuler(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      final OdeSolution(:times, :values, :evaluations) = solver.solve();

      expect(solver.steps, equals(100));
      expect(solver.tolerance, equals(1.0e-10));
      expect(solver.maxIterations, equals(20));
      expect(times, hasLength(101));
      expectValues(values.last, [math.pow(1 / 1.01, 100).toDouble()]);
      expect(evaluations, equals(100 * 2 * 3 + 101));
    });

    test("A single step of y' = -y", () {
      final OdeSolution(:times, :values) = BackwardEuler(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expect(times, orderedEquals([0, 1]));
      expectValues(values.last, [0.5]);
    });

    test('Nonlinear equations', () {
      final OdeSolution(:values) = BackwardEuler(
        equations: ['-y^2'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        steps: 1,
      ).solve();

      expectValues(values.last, [(math.sqrt(5) - 1) / 2]);
    });

    test('Order of convergence', () {
      for (final order in observedOrders(BackwardEuler.new)) {
        expect(order, const MoreOrLessEquals(1, precision: 0.15));
      }
    });

    test('Decays with large steps when the solution decays', () {
      final OdeSolution(:values) = BackwardEuler(
        equations: ['-10*y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 2,
        steps: 8,
      ).solve();

      expectValues(values.last, [math.pow(3.5, -8).toDouble()]);
    });

    test('Stiff equation with few steps', () {
      final OdeSolution(:values) = BackwardEuler(
        equations: ['-1000*(y - cos(t)) - sin(t)'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 10,
      ).solve();

      expectValues(values.last, [math.cos(10)], precision: 1e-3);
    });

    test("Robertson's chemical reactions", () {
      final OdeSolution(:values) = BackwardEuler(
        equations: [
          '-0.04*a + 10000*b*c',
          '0.04*a - 10000*b*c - 30000000*b^2',
          '30000000*b^2',
        ],
        variables: ['a', 'b', 'c'],
        initialValues: [1, 0, 0],
        start: 0,
        end: 40,
        steps: 400,
      ).solve();

      for (final [a, b, c] in values) {
        expect(a + b + c, const MoreOrLessEquals(1, precision: 1e-9));
        expect(b, greaterThanOrEqualTo(0));
      }

      expectValues(
        values.last,
        [0.7158270687193587, 9.185534764557e-6, 0.2841637457458766],
        precision: 2e-3,
      );
    });

    test('Integrates backwards', () {
      final OdeSolution(:times, :values) = BackwardEuler(
        equations: ['y'],
        variables: ['y'],
        initialValues: [math.e],
        start: 1,
        end: 0,
        steps: 1000,
      ).solve();

      expect(times.last, isZero);
      expectValues(values.last, [1], precision: 1e-3);
    });

    test("Throws when Newton's method doesn't converge", () {
      expect(
        () => BackwardEuler(
          equations: ['-y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 1,
          maxIterations: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              "Newton's method didn't converge in 1 iterations on the step "
              'from t = 0.0 to t = 0.01',
            ),
          ),
        ),
      );
    });

    test('Throws when the matrix of the linear system is singular', () {
      expect(
        () => BackwardEuler(
          equations: ['y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 1,
          steps: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              'The matrix I - h * J of the step from t = 0.0 is singular',
            ),
          ),
        ),
      );
    });

    test('Throws when the equations cannot be evaluated', () {
      expect(
        () => BackwardEuler(
          equations: ['log(y)'],
          variables: ['y'],
          initialValues: [0],
          start: 0,
          end: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith("Couldn't evaluate the equations at t = 0.01"),
          ),
        ),
      );
    });

    test('Object comparison', () {
      BackwardEuler create({
        double tolerance = 1e-10,
        int maxIterations = 20,
      }) => BackwardEuler(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
        tolerance: tolerance,
        maxIterations: maxIterations,
      );

      final solver = create();

      expect(solver, equals(create()));
      expect(solver.hashCode, equals(create().hashCode));
      expect(solver, isNot(create(tolerance: 1e-8)));
      expect(solver, isNot(create(maxIterations: 10)));
      expect(
        solver,
        isNot(
          ExplicitEuler(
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
      final solver = BackwardEuler(
        equations: ['-y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 1,
      );

      expect('$solver', equals('d(y)/dt = [-y]'));
    });
  });

  group('BackwardEuler validation', () {
    BackwardEuler create({double tolerance = 1e-10, int maxIterations = 20}) =>
        BackwardEuler(
          equations: ['-y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 1,
          tolerance: tolerance,
          maxIterations: maxIterations,
        );

    test('The tolerance must be positive and finite', () {
      for (final tolerance in [0.0, -1e-6, double.nan, double.infinity]) {
        expect(
          () => create(tolerance: tolerance),
          throwsA(isA<OdeException>()),
          reason: 'Tolerance $tolerance',
        );
      }
    });

    test('The maximum number of iterations must be positive', () {
      for (final maxIterations in [0, -1]) {
        expect(
          () => create(maxIterations: maxIterations),
          throwsA(isA<OdeException>()),
          reason: 'Max iterations $maxIterations',
        );
      }
    });

    test('The number of steps must be positive', () {
      expect(
        () => BackwardEuler(
          equations: ['-y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 1,
          steps: 0,
        ),
        throwsA(isA<OdeException>()),
      );
    });
  });
}
