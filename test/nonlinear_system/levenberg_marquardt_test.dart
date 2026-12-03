import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';

/// Checks that [actual] is equal to [expected], item by item, up to
/// [precision].
void expectPoint(
  List<double> actual,
  List<double> expected, {
  double precision = 1.0e-9,
}) {
  expect(actual.length, equals(expected.length));

  for (var i = 0; i < expected.length; i++) {
    expect(
      actual[i],
      MoreOrLessEquals(expected[i], precision: precision),
      reason: 'Item $i',
    );
  }
}

void main() {
  group('LevenbergMarquardt', () {
    test('Smoke test', () {
      final system = LevenbergMarquardt(
        functions: ['x^2 + y^2 - 4', 'x - y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      );

      final result = system.solve();

      expect(result.converged, isTrue);
      expect(result.residual, lessThanOrEqualTo(1.0e-10));
      expectPoint(result.solution, [math.sqrt2, math.sqrt2]);
      expect(result.guesses.last, orderedEquals(result.solution));
      expect(result.guesses.length, lessThanOrEqualTo(system.maxSteps));
    });

    test('Default values', () {
      final system = LevenbergMarquardt(
        functions: ['x - 1'],
        variables: ['x'],
        initialGuess: [0],
      );

      expect(system.tolerance, equals(1.0e-10));
      expect(system.maxSteps, equals(100));
    });

    test('System of three quadratic equations', () {
      final result = LevenbergMarquardt(
        functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
        variables: ['x', 'y', 'z'],
        initialGuess: [1.5, 1.5, 2.5],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 2, 3]);
    });

    test('Converges from an initial guess far from the solution', () {
      final result = LevenbergMarquardt(
        functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
        variables: ['x', 'y', 'z'],
        initialGuess: [10, -10, 10],
      ).solve();
      final (x, y, z) = (
        result.solution[0],
        result.solution[1],
        result.solution[2],
      );

      expect(result.converged, isTrue);
      expect(
        x * x + y * y + z * z,
        const MoreOrLessEquals(14, precision: 1.0e-9),
      );
      expect(x * y - z, const MoreOrLessEquals(-1, precision: 1.0e-9));
      expect(x + y * y, const MoreOrLessEquals(5, precision: 1.0e-9));
    });

    test('Rosenbrock function (Moré, Garbow, Hillstrom)', () {
      final result = LevenbergMarquardt(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 1]);
    });

    test('Powell singular function (Moré, Garbow, Hillstrom)', () {
      // The Jacobian matrix is singular at the solution (0, 0, 0, 0), so the
      // convergence is only linear, but the method still converges
      final result = LevenbergMarquardt(
        functions: [
          'x1 + 10*x2',
          'sqrt(5)*(x3 - x4)',
          '(x2 - 2*x3)^2',
          'sqrt(10)*(x1 - x4)^2',
        ],
        variables: ['x1', 'x2', 'x3', 'x4'],
        initialGuess: [3, -1, 0, 1],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [0, 0, 0, 0], precision: 1.0e-4);
    });

    test('Converges where the Jacobian matrix is singular', () {
      // The Jacobian matrix at the initial guess is [[-1, -1], [1, 1]], so
      // Newton's method can't compute the first step
      const functions = ['x^2 - y', 'x + y - 2'];

      expect(
        () => NewtonSystem(
          functions: functions,
          variables: ['x', 'y'],
          initialGuess: [-0.5, 0],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );

      final result = LevenbergMarquardt(
        functions: functions,
        variables: ['x', 'y'],
        initialGuess: [-0.5, 0],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 1]);
    });

    test('Converges where the plain Newton method diverges', () {
      // The plain Newton's method on atan(x) diverges when |x_0| > 1.39
      for (final x0 in [2.0, -5.0, 10.0]) {
        final result = LevenbergMarquardt(
          functions: ['atan(x)'],
          variables: ['x'],
          initialGuess: [x0],
        ).solve();

        expect(result.converged, isTrue, reason: 'x0 = $x0');
        expectPoint(result.solution, [0]);
      }

      // The full Newton step from 3 reaches a negative value, where log(x) is
      // not defined, so the step is rejected
      final result = LevenbergMarquardt(
        functions: ['log(x)'],
        variables: ['x'],
        initialGuess: [3],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1]);
    });

    test('Each guess reduces the norm of the functions', () {
      final system = LevenbergMarquardt(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
      );
      final result = system.solve();

      final norms = [system.initialGuess, ...result.guesses]
          .map(
            (guess) => system
                .evaluateOn(guess)
                .fold<double>(0, (sum, value) => sum + value * value),
          )
          .toList();

      for (var i = 1; i < norms.length; i++) {
        expect(norms[i], lessThan(norms[i - 1]), reason: 'Guess $i');
      }
    });

    test('Initial guess that already solves the system', () {
      final result = LevenbergMarquardt(
        functions: ['x - 1', 'y - 2'],
        variables: ['x', 'y'],
        initialGuess: [1, 2],
      ).solve();

      expect(result.converged, isTrue);
      expect(result.residual, equals(0));
      expect(result.solution, orderedEquals([1.0, 2.0]));
      expect(result.guesses.length, equals(1));
    });

    test('Stops at the maximum number of steps', () {
      final result = LevenbergMarquardt(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
        maxSteps: 2,
      ).solve();

      expect(result.converged, isFalse);
      expect(result.guesses.length, equals(2));
      expect(result.residual, greaterThan(1.0e-10));
    });

    test('Converges with a small Newton step', () {
      // The tolerance on the norm cannot be reached because of the rounding
      // errors of the large values, so the method stops when the step is small
      // enough
      final result = LevenbergMarquardt(
        functions: ['10000000000*(x^2 - 2)'],
        variables: ['x'],
        initialGuess: [1],
        tolerance: 1.0e-12,
      ).solve();

      expect(result.converged, isTrue);
      expect(result.residual, greaterThan(1.0e-12));
      expectPoint(result.solution, [math.sqrt2], precision: 1.0e-12);
    });

    test('Throws when the functions cannot be evaluated at the guess', () {
      expect(
        () => LevenbergMarquardt(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [-1, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is not finite', () {
      expect(
        () => LevenbergMarquardt(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [0, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws at a local minimum of the norm', () {
      // From the standard initial guess, the method reaches the local minimum
      // of the norm close to (11.41, -0.8968)
      expect(
        () => LevenbergMarquardt(
          functions: [
            '-13 + x + ((5 - y)*y - 2)*y',
            '-29 + x + ((y + 1)*y - 14)*y',
          ],
          variables: ['x', 'y'],
          initialGuess: [0.5, -2],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );

      // abs(x) + 1 has its minimum at x = 0
      expect(
        () => LevenbergMarquardt(
          functions: ['abs(x) + 1'],
          variables: ['x'],
          initialGuess: [1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the system has no solution', () {
      // x^2 + 1 has no real roots and its norm is minimum at x = 0
      expect(
        () => LevenbergMarquardt(
          functions: ['x^2 + 1'],
          variables: ['x'],
          initialGuess: [0.5],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );

      // The two circles don't intersect, and the Jacobian matrix is singular
      // everywhere. The method reaches the circle x^2 + y^2 = 2.5, where the
      // norm is minimum
      expect(
        () => LevenbergMarquardt(
          functions: ['x^2 + y^2 - 1', 'x^2 + y^2 - 4'],
          variables: ['x', 'y'],
          initialGuess: [1, 1],
        ).solve(),
        throwsA(
          isA<NonlinearSystemException>().having(
            (e) => e.message,
            'message',
            contains('local minimum'),
          ),
        ),
      );
    });

    test('Throws when the tolerance is too small for the rounding errors', () {
      // Close to the solution, no step reduces the norm anymore because of the
      // rounding errors, but the Newton step is larger than the tolerance
      expect(
        () => LevenbergMarquardt(
          functions: ['x^2 - 2'],
          variables: ['x'],
          initialGuess: [1],
          tolerance: 1.0e-300,
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Properties are unmodifiable copies', () {
      final functions = ['x - 1', 'y - 2'];
      final variables = ['x', 'y'];
      final initialGuess = [0.0, 0.0];

      final system = LevenbergMarquardt(
        functions: functions,
        variables: variables,
        initialGuess: initialGuess,
      );

      functions[0] = 'x';
      variables[0] = 'z';
      initialGuess[0] = 5;

      expect(system.functions, orderedEquals(['x - 1', 'y - 2']));
      expect(system.variables, orderedEquals(['x', 'y']));
      expect(system.initialGuess, orderedEquals([0.0, 0.0]));
    });

    test('Object comparison', () {
      LevenbergMarquardt system({
        List<String> functions = const ['x^2 - y', 'x + y'],
        double tolerance = 1.0e-10,
        int maxSteps = 100,
      }) => LevenbergMarquardt(
        functions: functions,
        variables: const ['x', 'y'],
        initialGuess: const [1, 2],
        tolerance: tolerance,
        maxSteps: maxSteps,
      );

      final a = system();
      final b = system();

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));

      expect(a, isNot(system(functions: ['x^2 - y', 'x - y'])));
      expect(a, isNot(system(tolerance: 1.0e-8)));
      expect(a, isNot(system(maxSteps: 10)));

      // Same parameters, different algorithm
      final newton = NewtonSystem(
        functions: const ['x^2 - y', 'x + y'],
        variables: const ['x', 'y'],
        initialGuess: const [1, 2],
        maxSteps: 100,
      );
      expect(a, isNot(newton));
    });

    test('Making sure that toString works properly', () {
      final system = LevenbergMarquardt(
        functions: ['x^2 + y^2 - 4', 'x - y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      );

      expect('$system', equals('F(x, y) = [x^2 + y^2 - 4, x - y]'));
    });

    group('Roots tests', () {
      void verifySolution({
        required List<String> functions,
        required List<String> variables,
        required List<double> initialGuess,
        required List<double> expectedSolution,
      }) {
        final result = LevenbergMarquardt(
          functions: functions,
          variables: variables,
          initialGuess: initialGuess,
        ).solve();

        expect(result.converged, isTrue);
        expect(result.guesses.length, isNonZero);
        expectPoint(result.solution, expectedSolution);
      }

      test('Test 1', () {
        verifySolution(
          functions: ['x + y - 3', 'x - y - 1'],
          variables: ['x', 'y'],
          initialGuess: [0, 0],
          expectedSolution: [2, 1],
        );
      });

      test('Test 2', () {
        verifySolution(
          functions: ['x^2 + y^2 - 25', 'x - y - 1'],
          variables: ['x', 'y'],
          initialGuess: [5, 3],
          expectedSolution: [4, 3],
        );
      });

      test('Test 3', () {
        verifySolution(
          functions: ['e^x - y', 'x + y - 1'],
          variables: ['x', 'y'],
          initialGuess: [0.5, 0.5],
          expectedSolution: [0, 1],
        );
      });

      test('Test 4', () {
        verifySolution(
          functions: ['log(x) + log(y)', 'x - 2*y'],
          variables: ['x', 'y'],
          initialGuess: [1, 1],
          expectedSolution: [math.sqrt2, math.sqrt1_2],
        );
      });

      test('Test 5', () {
        verifySolution(
          functions: ['x - cos(y)', 'y - sin(x)'],
          variables: ['x', 'y'],
          initialGuess: [0.5, 0.5],
          expectedSolution: [0.768169156736796, 0.694819690730788],
        );
      });

      test('Test 6', () {
        verifySolution(
          functions: ['x + y + z - 6', 'x*y*z - 6', 'x^2 + y^2 + z^2 - 14'],
          variables: ['x', 'y', 'z'],
          initialGuess: [0.8, 2.3, 3.1],
          expectedSolution: [1, 2, 3],
        );
      });

      test('Test 7', () {
        verifySolution(
          functions: [
            '3*x1 - cos(x2*x3) - 0.5',
            'x1^2 - 81*(x2 + 0.1)^2 + sin(x3) + 1.06',
            'e^(-x1*x2) + 20*x3 + (10*pi - 3)/3',
          ],
          variables: ['x1', 'x2', 'x3'],
          initialGuess: [0.1, 0.1, -0.1],
          expectedSolution: [0.5, 0, -math.pi / 6],
        );
      });

      test('Test 8', () {
        verifySolution(
          functions: ['a + b - 3', 'b + c - 5', 'c + d - 7', 'a*d - 4'],
          variables: ['a', 'b', 'c', 'd'],
          initialGuess: [1.2, 1.8, 3.3, 3.9],
          expectedSolution: [1, 2, 3, 4],
        );
      });

      test('Test 9', () {
        verifySolution(
          functions: ['x^3 - 2*x - 5'],
          variables: ['x'],
          initialGuess: [2],
          expectedSolution: [2.094551481542327],
        );
      });
    });
  });
}
