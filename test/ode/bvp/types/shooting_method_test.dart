import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../../../double_approximation_matcher.dart';
import '../../ode_test_utils.dart';

double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;

double _tanh(double x) => (math.exp(2 * x) - 1) / (math.exp(2 * x) + 1);

void main() {
  group('ShootingMethod', () {
    test('Smoke test', () {
      // y'' = -y with y(0) = 0 and y(pi/2) = 1, whose solution is sin(t)
      final solver = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: math.pi / 2,
      );
      final OdeSolution(:times, :values, :evaluations) = solver.solve();

      expect(solver.initialGuess, isNull);
      expect(solver.stiff, isFalse);
      expect(solver.relativeTolerance, equals(1e-8));
      expect(solver.absoluteTolerance, equals(1e-10));
      expect(solver.maxSteps, equals(10000));
      expect(solver.tolerance, equals(1e-6));
      expect(solver.maxIterations, equals(50));

      expect(times.first, isZero);
      expect(times.last, equals(math.pi / 2));
      expectValues(values.first, [0, 1], precision: 1e-6);
      expectValues(values.last, [1, 0], precision: 1e-6);
      expectValues(
        solver.solve().evaluateAt(1),
        [math.sin(1), math.cos(1)],
        precision: 1e-6,
      );
      // The evaluations of all the initial value problems are counted: a
      // linear problem needs at least three of them (the initial guess, the
      // Jacobian and the corrected guess)
      expect(evaluations, greaterThan(3 * (times.length - 1)));
    });

    test('Nonlinear problem', () {
      // y'' = (y')^2 with y(0) = 0 and y(1) = 1, whose solution is
      // -log(1 - c * t) with c = 1 - 1/e
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', 'v^2'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: 1,
      ).solve();

      expectValues(values.first, [0, 1 - 1 / math.e], precision: 1e-5);
      expect(values.last.first, const MoreOrLessEquals(1, precision: 2e-6));
    });

    test("Bratu's problem has two solutions", () {
      // y'' = -e^y with y(0) = y(1) = 0. The solutions are
      // y(t) = -2 * log(cosh((t - 1/2) * k / 2) / cosh(k / 4)), where k is a
      // root of k = sqrt(2) * cosh(k / 4). The smaller root is the limit of
      // the fixed point iterations
      var k = 1.0;
      for (var i = 0; i < 100; ++i) {
        k = math.sqrt2 * _cosh(k / 4);
      }
      double exact(double t) =>
          -2 * math.log(_cosh((t - 0.5) * k / 2) / _cosh(k / 4));

      ShootingMethod create({List<double>? initialGuess}) => ShootingMethod(
        equations: ['v', '-(e^y)'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [0, null],
        start: 0,
        end: 1,
        initialGuess: initialGuess,
      );

      final lower = create().solve();
      expect(
        lower.values.first.last,
        MoreOrLessEquals(k * _tanh(k / 4), precision: 1e-6),
      );
      for (final t in [0.25, 0.5, 0.75]) {
        expect(
          lower.evaluateAt(t).first,
          MoreOrLessEquals(exact(t), precision: 1e-6),
        );
      }

      // The other solution is much larger, and it's found from a guess
      // close to it
      final upper = create(initialGuess: [10]).solve();
      expect(upper.values.first.last, greaterThan(10));
      expect(upper.evaluateAt(0.5).first, greaterThan(4));
      expect(
        upper.values.last.first,
        const MoreOrLessEquals(0, precision: 2e-6),
      );
    });

    test('All the conditions at the end', () {
      // y'' = 6t with y(1) = 1 and y'(1) = 3, whose solution is t^3
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '6*t'],
        variables: ['y', 'v'],
        startValues: [null, null],
        endValues: [1, 3],
        start: 0,
        end: 1,
      ).solve();

      expectValues(values.first, [0, 0], precision: 1e-6);
    });

    test('A condition on the derivative', () {
      // y'' = -y with y'(0) = 1 and y(1) = sin(1) + 2 * cos(1), whose
      // solution is sin(t) + 2 * cos(t)
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [null, 1],
        endValues: [math.sin(1) + 2 * math.cos(1), null],
        start: 0,
        end: 1,
      ).solve();

      expectValues(values.first, [2, 1], precision: 1e-6);
    });

    test('No unknown start values', () {
      // It's an initial value problem, solved by a single shot
      final solution = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [1, 0],
        endValues: [null, null],
        start: 0,
        end: 1,
      ).solve();

      final expected = DormandPrince(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        initialValues: [1, 0],
        start: 0,
        end: 1,
        relativeTolerance: 1e-8,
        absoluteTolerance: 1e-10,
      ).solve();

      expect(solution.values, equals(expected.values));
      expect(solution.evaluations, equals(expected.evaluations));
      // The interpolation of DormandPrince is kept
      expect(solution.evaluateAt(0.3), equals(expected.evaluateAt(0.3)));
    });

    test('The end can be smaller than the start', () {
      // y'' = -y with y(pi/2) = 1 and y(0) = 0, whose solution is sin(t)
      final OdeSolution(:times, :values) = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [1, null],
        endValues: [0, null],
        start: math.pi / 2,
        end: 0,
      ).solve();

      expect(times.last, isZero);
      expectValues(values.first, [1, 0], precision: 1e-6);
      expectValues(values.last, [0, 1], precision: 1e-6);
    });

    test('Custom time variable', () {
      // y'' = 6x with y(0) = 0 and y(1) = 1, whose solution is x^3
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '6*x'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: 1,
        timeVariable: 'x',
      ).solve();

      expectValues(values.first, [0, 0], precision: 1e-6);
    });

    test('Stiff initial value problems', () {
      final stiff = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: math.pi / 2,
        stiff: true,
        relativeTolerance: 1e-6,
        absoluteTolerance: 1e-9,
        tolerance: 1e-4,
      ).solve();

      expectValues(stiff.values.first, [0, 1], precision: 1e-4);

      // Rosenbrock23 has order 2, so it needs more steps than DormandPrince
      final nonStiff = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: math.pi / 2,
        relativeTolerance: 1e-6,
        absoluteTolerance: 1e-9,
        tolerance: 1e-4,
      ).solve();

      expect(stiff.times.length, greaterThan(nonStiff.times.length));
    });

    test('Problem with fast growing solutions', () {
      // y'' = 100 * y with y(0) = 1 and y(1) = 0. The solution is
      // sinh(10 * (1 - t)) / sinh(10), so y'(0) = -10 / tanh(10), and the
      // other solutions grow like exp(10 * t)
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '100*y'],
        variables: ['y', 'v'],
        startValues: [1, null],
        endValues: [0, null],
        start: 0,
        end: 1,
      ).solve();

      expectValues(values.first, [1, -10 / _tanh(10)], precision: 1e-9);
      expect(values.last.first, const MoreOrLessEquals(0, precision: 1e-6));
    });

    test('Throws when the solutions grow too quickly', () {
      // y'' = 2500 * y with y(0) = 1 and y(1) = 0, whose solution has
      // y'(0) = -50 / tanh(50), which is -50 in double precision. A change
      // of y'(0) by a single ulp changes y(1) by about 3e5, so y(1) can't be
      // made close to zero
      expect(
        () => ShootingMethod(
          equations: ['v', '2500*y'],
          variables: ['y', 'v'],
          startValues: [1, null],
          endValues: [0, null],
          start: 0,
          end: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              "Newton's method couldn't reduce the residuals of the boundary "
              'conditions',
            ),
          ),
        ),
      );
    });

    test('Halves the Newton step when the shot cannot be integrated', () {
      // y'' = (y')^2 with y(0) = 0 and y(1) = 3, whose solution is
      // -log(1 - c * t) with c = 1 - e^-3. The first Newton step from c = 0
      // is about c = 3, whose solution has a singularity at t = 1/3, so the
      // step is halved until it can be integrated
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', 'v^2'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [3, null],
        start: 0,
        end: 1,
      ).solve();

      expectValues(values.first, [0, 1 - math.exp(-3)], precision: 1e-6);
      expect(values.last.first, const MoreOrLessEquals(3, precision: 4e-6));
    });

    test('Converges on the last iteration', () {
      // A linear problem converges with a single Newton step, which is the
      // only iteration allowed
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: math.pi / 2,
        maxIterations: 1,
      ).solve();

      expectValues(values.first, [0, 1], precision: 1e-6);
    });

    test("Throws when Newton's method doesn't converge", () {
      expect(
        () => ShootingMethod(
          equations: ['v', '-(e^y)'],
          variables: ['y', 'v'],
          startValues: [0, null],
          endValues: [0, null],
          start: 0,
          end: 1,
          maxIterations: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith("Newton's method didn't converge in 1 iterations"),
          ),
        ),
      );
    });

    test('Throws when the problem has no solution', () {
      // The solutions of y'' = -y with y(0) = 0 are c * sin(t), which are all
      // zero at pi. The computed y(pi) is not exactly zero, but its changes
      // are as small as the errors of the integration
      expect(
        () => ShootingMethod(
          equations: ['v', '-y'],
          variables: ['y', 'v'],
          startValues: [0, null],
          endValues: [1, null],
          start: 0,
          end: math.pi,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              'The Jacobian matrix of the boundary conditions is singular',
            ),
          ),
        ),
      );
    });

    test('Problem with infinitely many solutions', () {
      // The solutions of y'' = -y with y(0) = y(pi) = 0 are c * sin(t): the
      // default guess y'(0) = 0 is one of them
      final OdeSolution(:values) = ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [0, null],
        start: 0,
        end: math.pi,
      ).solve();

      expectValues(values.first, [0, 0]);
      expectValues(values.last, [0, 0]);
    });

    test('Throws when the Jacobian matrix is singular', () {
      // p' = 0, q' = 0, w' = p + q and u' = p + q, with w(0) = u(0) = 0 and
      // w(1) = u(1) = 1: both conditions only depend on p + q, so the
      // columns of the Jacobian matrix are equal
      expect(
        () => ShootingMethod(
          equations: ['0', '0', 'p + q', 'p + q'],
          variables: ['p', 'q', 'w', 'u'],
          startValues: [null, null, 0, 0],
          endValues: [null, null, 1, 1],
          start: 0,
          end: 1,
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              'The Jacobian matrix of the boundary conditions is singular at '
              'the start values [0.0, 0.0]',
            ),
          ),
        ),
      );
    });

    test('Throws when a shot of the Jacobian cannot be integrated', () {
      // The solution of v' = v^2 with v(0) = c is c / (1 - c * t), which has
      // a singularity at t = 1/c. It's defined on [0, 1] when c = 0.99999,
      // but not when c is increased to approximate the Jacobian matrix
      expect(
        () => ShootingMethod(
          equations: ['v', 'v^2'],
          variables: ['y', 'v'],
          startValues: [0, null],
          endValues: [1, null],
          start: 0,
          end: 1,
          initialGuess: [0.99999],
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              "The initial value problem couldn't be solved with the start "
              'values [1.00009',
            ),
          ),
        ),
      );
    });

    test('Throws when the initial guess cannot be integrated', () {
      // The solution of v' = v^2 with v(0) = 2 is 2 / (1 - 2t), which has a
      // singularity at t = 1/2
      expect(
        () => ShootingMethod(
          equations: ['v', 'v^2'],
          variables: ['y', 'v'],
          startValues: [0, null],
          endValues: [1, null],
          start: 0,
          end: 1,
          initialGuess: [2],
        ).solve(),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith(
              "The initial value problem couldn't be solved with the initial "
              'guess [2.0]: The step size became too small',
            ),
          ),
        ),
      );
    });

    test('Object comparison', () {
      ShootingMethod create({
        List<double>? initialGuess,
        bool stiff = false,
        double relativeTolerance = 1e-8,
        double absoluteTolerance = 1e-10,
        int maxSteps = 10000,
        double tolerance = 1e-6,
        int maxIterations = 50,
      }) => ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: [0, null],
        endValues: [1, null],
        start: 0,
        end: 1,
        initialGuess: initialGuess,
        stiff: stiff,
        relativeTolerance: relativeTolerance,
        absoluteTolerance: absoluteTolerance,
        maxSteps: maxSteps,
        tolerance: tolerance,
        maxIterations: maxIterations,
      );

      expect(create(), equals(create()));
      expect(create().hashCode, equals(create().hashCode));
      expect(
        create(initialGuess: [1]),
        equals(create(initialGuess: [1])),
      );
      expect(
        create(initialGuess: [1]).hashCode,
        equals(create(initialGuess: [1]).hashCode),
      );
      expect(create(), isNot(create(initialGuess: [0])));
      expect(create(initialGuess: [1]), isNot(create(initialGuess: [2])));
      expect(create(), isNot(create(stiff: true)));
      expect(create(), isNot(create(relativeTolerance: 1e-6)));
      expect(create(), isNot(create(absoluteTolerance: 1e-8)));
      expect(create(), isNot(create(maxSteps: 100)));
      expect(create(), isNot(create(tolerance: 1e-4)));
      expect(create(), isNot(create(maxIterations: 10)));
    });
  });

  group('ShootingMethod validation', () {
    ShootingMethod create({
      List<double>? initialGuess,
      double relativeTolerance = 1e-8,
      double absoluteTolerance = 1e-10,
      int maxSteps = 10000,
      double tolerance = 1e-6,
      int maxIterations = 50,
    }) => ShootingMethod(
      equations: ['v', '-y'],
      variables: ['y', 'v'],
      startValues: [0, null],
      endValues: [1, null],
      start: 0,
      end: 1,
      initialGuess: initialGuess,
      relativeTolerance: relativeTolerance,
      absoluteTolerance: absoluteTolerance,
      maxSteps: maxSteps,
      tolerance: tolerance,
      maxIterations: maxIterations,
    );

    test('There must be a finite guess per unknown start value', () {
      for (final guess in [
        <double>[],
        [1.0, 2.0],
        [double.nan],
        [double.infinity],
      ]) {
        expect(
          () => create(initialGuess: guess),
          throwsA(isA<OdeException>()),
          reason: 'Guess $guess',
        );
      }

      final guess = [1.0];
      final solver = create(initialGuess: guess);
      guess[0] = 2;
      expect(solver.initialGuess, orderedEquals([1]));
      expect(() => solver.initialGuess![0] = 3, throwsUnsupportedError);
    });

    test('The tolerances must be positive and finite', () {
      for (final value in [0.0, -1e-6, double.nan, double.infinity]) {
        expect(
          () => create(relativeTolerance: value),
          throwsA(isA<OdeException>()),
        );
        expect(
          () => create(absoluteTolerance: value),
          throwsA(isA<OdeException>()),
        );
        expect(() => create(tolerance: value), throwsA(isA<OdeException>()));
      }
    });

    test('The maximum numbers of steps and iterations must be positive', () {
      for (final value in [0, -1]) {
        expect(() => create(maxSteps: value), throwsA(isA<OdeException>()));
        expect(
          () => create(maxIterations: value),
          throwsA(isA<OdeException>()),
        );
      }
    });
  });
}
