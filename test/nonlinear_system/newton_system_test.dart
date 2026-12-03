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
  group('NewtonSystem', () {
    test('Smoke test', () {
      final system = NewtonSystem(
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
      final system = NewtonSystem(
        functions: ['x - 1'],
        variables: ['x'],
        initialGuess: [0],
      );

      expect(system.tolerance, equals(1.0e-10));
      expect(system.maxSteps, equals(50));
    });

    test('System of three quadratic equations', () {
      final result = NewtonSystem(
        functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
        variables: ['x', 'y', 'z'],
        initialGuess: [1.5, 1.5, 2.5],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 2, 3]);
    });

    test('Transcendental system', () {
      final system = NewtonSystem(
        functions: ['sin(x) + y - 1', 'x - cos(y)'],
        variables: ['x', 'y'],
        initialGuess: [0, 0],
      );

      final result = system.solve();
      final (x, y) = (result.solution[0], result.solution[1]);

      expect(result.converged, isTrue);
      expect(math.sin(x) + y - 1, const MoreOrLessEquals(0, precision: 1e-10));
      expect(x - math.cos(y), const MoreOrLessEquals(0, precision: 1e-10));
    });

    test('Rosenbrock function (Moré, Garbow, Hillstrom)', () {
      final result = NewtonSystem(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 1]);
    });

    test('Freudenstein-Roth function (Moré, Garbow, Hillstrom)', () {
      const functions = [
        '-13 + x + ((5 - y)*y - 2)*y',
        '-29 + x + ((y + 1)*y - 14)*y',
      ];

      // Converges from an initial guess near the solution
      final result = NewtonSystem(
        functions: functions,
        variables: ['x', 'y'],
        initialGuess: [6, 3],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [5, 4]);

      // From the standard initial guess, the method reaches the line where the
      // Jacobian matrix is singular, near a local minimum of the norm
      expect(
        () => NewtonSystem(
          functions: functions,
          variables: ['x', 'y'],
          initialGuess: [0.5, -2],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Powell singular function (Moré, Garbow, Hillstrom)', () {
      // The Jacobian matrix is singular at the solution (0, 0, 0, 0), so the
      // convergence is only linear, but the method still converges
      final result = NewtonSystem(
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

    test('The line search makes it converge where Newton diverges', () {
      // The plain Newton's method on atan(x) diverges when |x_0| > 1.39
      for (final x0 in [2.0, -5.0, 10.0]) {
        final result = NewtonSystem(
          functions: ['atan(x)'],
          variables: ['x'],
          initialGuess: [x0],
        ).solve();

        expect(result.converged, isTrue, reason: 'x0 = $x0');
        expectPoint(result.solution, [0]);
      }

      // The full Newton step from 3 reaches a negative value, where log(x) is
      // not defined
      final result = NewtonSystem(
        functions: ['log(x)'],
        variables: ['x'],
        initialGuess: [3],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1]);
    });

    test('Quadratic convergence close to the solution', () {
      final result = NewtonSystem(
        functions: ['x^2 + y^2 - 4', 'x - y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      ).solve();

      // The error is (about) squared on each step
      final errors = result.guesses
          .map((guess) => (guess[0] - math.sqrt2).abs())
          .toList();

      expect(errors[1], lessThan(errors[0] * errors[0]));
      expect(errors[2], lessThan(errors[1] * errors[1]));
    });

    test('Initial guess that already solves the system', () {
      final result = NewtonSystem(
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
      final result = NewtonSystem(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
        maxSteps: 2,
      ).solve();

      expect(result.converged, isFalse);
      expect(result.guesses.length, equals(2));
      expect(result.residual, greaterThan(result.solution.length * 1.0e-10));
    });

    test('Stops at the maximum number of steps without a solution', () {
      // x^2 + 1 has no real roots
      final result = NewtonSystem(
        functions: ['x^2 + 1'],
        variables: ['x'],
        initialGuess: [0.5],
        maxSteps: 20,
      ).solve();

      expect(result.converged, isFalse);
      expect(result.guesses.length, equals(20));
      expect(result.residual, greaterThanOrEqualTo(1));
    });

    test('Converges with a small full step', () {
      // The tolerance on the norm cannot be reached because of the rounding
      // errors of the large values, so the method stops when the full step is
      // small enough
      final result = NewtonSystem(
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
        () => NewtonSystem(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [-1, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is not finite', () {
      expect(
        () => NewtonSystem(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [0, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is singular', () {
      // The two equations have no common solution
      expect(
        () => NewtonSystem(
          functions: ['x^2 + y^2 - 1', 'x^2 + y^2 - 4'],
          variables: ['x', 'y'],
          initialGuess: [1, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the line search fails', () {
      // abs(x) + 1 has its minimum at x = 0, where the central difference
      // derivative is 0 but the numerical derivative near 0 is not, so the
      // method reaches a point where the norm can't be reduced
      expect(
        () => NewtonSystem(
          functions: ['abs(x) + 1'],
          variables: ['x'],
          initialGuess: [1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Evaluates the functions and the Jacobian matrix', () {
      final system = NewtonSystem(
        functions: ['x^2 + y', 'x*y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      );

      expect(system.evaluateOn([2, 3]), orderedEquals([7.0, 6.0]));

      final jacobian = system.evaluateJacobianOn([2, 3]);
      expect(jacobian(0, 0), const MoreOrLessEquals(4, precision: 1.0e-8));
      expect(jacobian(0, 1), const MoreOrLessEquals(1, precision: 1.0e-8));
      expect(jacobian(1, 0), const MoreOrLessEquals(3, precision: 1.0e-8));
      expect(jacobian(1, 1), const MoreOrLessEquals(2, precision: 1.0e-8));

      expect(
        () => system.evaluateOn([1]),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('Properties are unmodifiable copies', () {
      final functions = ['x - 1', 'y - 2'];
      final variables = ['x', 'y'];
      final initialGuess = [0.0, 0.0];

      final system = NewtonSystem(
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

      expect(() => system.functions.add('x'), throwsUnsupportedError);
      expect(() => system.variables.add('z'), throwsUnsupportedError);
      expect(() => system.initialGuess.add(1), throwsUnsupportedError);
    });

    test('Object comparison', () {
      NewtonSystem system({
        List<String> functions = const ['x^2 - y', 'x + y'],
        List<String> variables = const ['x', 'y'],
        List<double> initialGuess = const [1, 2],
        double tolerance = 1.0e-10,
        int maxSteps = 50,
      }) => NewtonSystem(
        functions: functions,
        variables: variables,
        initialGuess: initialGuess,
        tolerance: tolerance,
        maxSteps: maxSteps,
      );

      final a = system();
      final b = system();

      expect(a, equals(b));
      expect(a == a, isTrue);
      expect(a.hashCode, equals(b.hashCode));

      expect(a, isNot(system(functions: ['x^2 - y', 'x - y'])));
      expect(a, isNot(system(variables: ['y', 'x'])));
      expect(a, isNot(system(initialGuess: [1, 3])));
      expect(a, isNot(system(tolerance: 1.0e-8)));
      expect(a, isNot(system(maxSteps: 10)));
      expect(a == Object(), isFalse);
    });

    test('Making sure that toString works properly', () {
      final system = NewtonSystem(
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
        final result = NewtonSystem(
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
          functions: ['x*y - 6', 'x + y - 5'],
          variables: ['x', 'y'],
          initialGuess: [1, 4],
          expectedSolution: [2, 3],
        );
      });

      test('Test 4', () {
        verifySolution(
          functions: ['e^x - y', 'x + y - 1'],
          variables: ['x', 'y'],
          initialGuess: [0.5, 0.5],
          expectedSolution: [0, 1],
        );
      });

      test('Test 5', () {
        verifySolution(
          functions: ['x^2 + y - 11', 'x + y^2 - 7'],
          variables: ['x', 'y'],
          initialGuess: [2.5, 1.5],
          expectedSolution: [3, 2],
        );
      });

      test('Test 6', () {
        verifySolution(
          functions: ['log(x) + log(y)', 'x - 2*y'],
          variables: ['x', 'y'],
          initialGuess: [1, 1],
          expectedSolution: [math.sqrt2, math.sqrt1_2],
        );
      });

      test('Test 7', () {
        verifySolution(
          functions: ['sqrt(x) + sqrt(y) - 3', 'x - y - 3'],
          variables: ['x', 'y'],
          initialGuess: [3, 2],
          expectedSolution: [4, 1],
        );
      });

      test('Test 8', () {
        verifySolution(
          functions: ['x^3 - 3*x*y^2 - 1', '3*x^2*y - y^3'],
          variables: ['x', 'y'],
          initialGuess: [-0.4, 0.8],
          expectedSolution: [-0.5, math.sqrt(3) / 2],
        );
      });

      test('Test 9', () {
        verifySolution(
          functions: ['x^2 - 2*x - y + 0.5', 'x^2 + 4*y^2 - 4'],
          variables: ['x', 'y'],
          initialGuess: [2, 0.25],
          expectedSolution: [1.900676726367066, 0.311218565419294],
        );
      });

      test('Test 10', () {
        verifySolution(
          functions: ['x^2 - 2*x - y + 0.5', 'x^2 + 4*y^2 - 4'],
          variables: ['x', 'y'],
          initialGuess: [-0.5, 1],
          expectedSolution: [-0.222214555059722, 0.993808418599834],
        );
      });

      test('Test 11', () {
        verifySolution(
          functions: ['x - cos(y)', 'y - sin(x)'],
          variables: ['x', 'y'],
          initialGuess: [0.5, 0.5],
          expectedSolution: [0.768169156736796, 0.694819690730788],
        );
      });

      test('Test 12', () {
        verifySolution(
          functions: ['sin(x) - y', 'x^2 + y^2 - 1'],
          variables: ['x', 'y'],
          initialGuess: [0.5, 0.5],
          expectedSolution: [0.739085133215161, 0.673612029183215],
        );
      });

      test('Test 13', () {
        verifySolution(
          functions: ['x + y + z - 6', 'x*y*z - 6', 'x^2 + y^2 + z^2 - 14'],
          variables: ['x', 'y', 'z'],
          initialGuess: [0.8, 2.3, 3.1],
          expectedSolution: [1, 2, 3],
        );
      });

      test('Test 14', () {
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

      test('Test 15', () {
        verifySolution(
          functions: ['a + b - 3', 'b + c - 5', 'c + d - 7', 'a*d - 4'],
          variables: ['a', 'b', 'c', 'd'],
          initialGuess: [1.2, 1.8, 3.3, 3.9],
          expectedSolution: [1, 2, 3, 4],
        );
      });

      test('Test 16', () {
        verifySolution(
          functions: ['x^3 - 2*x - 5'],
          variables: ['x'],
          initialGuess: [2],
          expectedSolution: [2.094551481542327],
        );
      });

      test('Test 17', () {
        verifySolution(
          functions: ['cos(x) - x'],
          variables: ['x'],
          initialGuess: [0.5],
          expectedSolution: [0.739085133215161],
        );
      });
    });
  });

  group('NonLinearSystem validation', () {
    void expectThrows(
      Object Function() create, {
      Matcher matcher = const TypeMatcher<NonlinearSystemException>(),
    }) => expect(create, throwsA(matcher));

    test('The functions must not be empty', () {
      expectThrows(
        () => NewtonSystem(functions: [], variables: ['x'], initialGuess: [0]),
      );
    });

    test('There must be one function per variable', () {
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1'],
          variables: ['x', 'y'],
          initialGuess: [0, 0],
        ),
      );
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1', 'x + 1'],
          variables: ['x'],
          initialGuess: [0],
        ),
      );
    });

    test('The functions must be valid', () {
      for (final function in ['x + z', '3x - 1', 'x +', 'foo(x)']) {
        expectThrows(
          () => NewtonSystem(
            functions: ['x - y', function],
            variables: ['x', 'y'],
            initialGuess: [0, 0],
          ),
        );
      }
    });

    test('The variables must be valid', () {
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1', 'x + 1'],
          variables: ['x', 'x'],
          initialGuess: [0, 0],
        ),
        matcher: isA<ExpressionParserException>(),
      );
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1', 'x + 1'],
          variables: ['x', 'pi'],
          initialGuess: [0, 0],
        ),
        matcher: isA<ExpressionParserException>(),
      );
    });

    test('The initial guess must have one finite value per variable', () {
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [0],
        ),
      );
      expectThrows(
        () => NewtonSystem(
          functions: ['x - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [0, 0, 0],
        ),
      );

      for (final value in [double.nan, double.infinity]) {
        expectThrows(
          () => NewtonSystem(
            functions: ['x - 1', 'y'],
            variables: ['x', 'y'],
            initialGuess: [0, value],
          ),
        );
      }
    });

    test('The tolerance must be positive and finite', () {
      for (final tolerance in [0.0, -1.0, double.nan, double.infinity]) {
        expectThrows(
          () => NewtonSystem(
            functions: ['x - 1'],
            variables: ['x'],
            initialGuess: [0],
            tolerance: tolerance,
          ),
        );
      }
    });

    test('The maximum number of steps must be positive', () {
      for (final maxSteps in [0, -1]) {
        expectThrows(
          () => NewtonSystem(
            functions: ['x - 1'],
            variables: ['x'],
            initialGuess: [0],
            maxSteps: maxSteps,
          ),
        );
      }
    });
  });
}
