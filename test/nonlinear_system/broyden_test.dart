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
  group('Broyden', () {
    test('Smoke test', () {
      final system = Broyden(
        functions: ['x^2 + y^2 - 4', 'x - y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      );

      final result = system.solve();

      expect(result.converged, isTrue);
      expect(result.residual, lessThanOrEqualTo(1.0e-10));
      expectPoint(result.solution, [math.sqrt2, math.sqrt2]);
      expect(result.guesses.last, orderedEquals(result.solution));
    });

    test('Default values', () {
      final system = Broyden(
        functions: ['x - 1'],
        variables: ['x'],
        initialGuess: [0],
      );

      expect(system.tolerance, equals(1.0e-10));
      expect(system.maxSteps, equals(100));
    });

    test('System of three quadratic equations', () {
      final result = Broyden(
        functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
        variables: ['x', 'y', 'z'],
        initialGuess: [1.5, 1.5, 2.5],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1, 2, 3]);
    });

    test('Transcendental system', () {
      final result = Broyden(
        functions: ['sin(x) + y - 1', 'x - cos(y)'],
        variables: ['x', 'y'],
        initialGuess: [0, 0],
      ).solve();

      final (x, y) = (result.solution[0], result.solution[1]);

      expect(result.converged, isTrue);
      expect(math.sin(x) + y - 1, const MoreOrLessEquals(0, precision: 1e-10));
      expect(x - math.cos(y), const MoreOrLessEquals(0, precision: 1e-10));
    });

    test('Rosenbrock function (Moré, Garbow, Hillstrom)', () {
      final result = Broyden(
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

      final result = Broyden(
        functions: functions,
        variables: ['x', 'y'],
        initialGuess: [6, 3],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [5, 4]);

      // From the standard initial guess, the method reaches a local minimum of
      // the norm, as NewtonSystem does
      expect(
        () => Broyden(
          functions: functions,
          variables: ['x', 'y'],
          initialGuess: [0.5, -2],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Powell singular function (Moré, Garbow, Hillstrom)', () {
      final result = Broyden(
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

    test('Broyden tridiagonal function (Moré, Garbow, Hillstrom)', () {
      // f_i = (3 - 2*x_i)*x_i - x_(i-1) - 2*x_(i+1) + 1, with x_0 = x_6 = 0
      const variables = ['x1', 'x2', 'x3', 'x4', 'x5'];
      final functions = List<String>.generate(5, (i) {
        final previous = i == 0 ? '0' : variables[i - 1];
        final next = i == 4 ? '0' : variables[i + 1];

        return '(3 - 2*${variables[i]})*${variables[i]} - $previous - 2*$next '
            '+ 1';
      });

      final broyden = Broyden(
        functions: functions,
        variables: variables,
        initialGuess: List.filled(5, -1),
      ).solve();
      final newton = NewtonSystem(
        functions: functions,
        variables: variables,
        initialGuess: List.filled(5, -1),
      ).solve();

      expect(broyden.converged, isTrue);
      expectPoint(broyden.solution, newton.solution);
    });

    test('Same solutions as NewtonSystem, with more steps', () {
      const systems = [
        (['x^2 + y^2 - 4', 'x - y'], [1.0, 1.0]),
        (['sin(x) + y - 1', 'x - cos(y)'], [0.0, 0.0]),
        (['x*y - 2', 'x + y - 3'], [0.5, 1.5]),
      ];

      for (final (functions, initialGuess) in systems) {
        final broyden = Broyden(
          functions: functions,
          variables: ['x', 'y'],
          initialGuess: initialGuess,
        ).solve();
        final newton = NewtonSystem(
          functions: functions,
          variables: ['x', 'y'],
          initialGuess: initialGuess,
        ).solve();

        expect(broyden.converged, isTrue, reason: '$functions');
        expectPoint(broyden.solution, newton.solution);
        expect(
          broyden.guesses.length,
          greaterThanOrEqualTo(newton.guesses.length),
          reason: '$functions',
        );
      }
    });

    test('Superlinear convergence close to the solution', () {
      final result = Broyden(
        functions: ['x^2 + y^2 - 4', 'x - y'],
        variables: ['x', 'y'],
        initialGuess: [1, 1],
      ).solve();

      // The ratio between consecutive errors goes to zero
      final errors = result.guesses
          .map((guess) => (guess[0] - math.sqrt2).abs())
          .where((error) => error > 0)
          .toList();
      final ratios = List<double>.generate(
        errors.length - 1,
        (i) => errors[i + 1] / errors[i],
      );

      expect(ratios.length, greaterThanOrEqualTo(3));
      expect(ratios.last, lessThan(ratios[ratios.length - 3]));
      expect(ratios.last, lessThan(1.0e-2));
    });

    test('Linear systems are solved in few steps', () {
      // The first approximation is the exact Jacobian matrix
      final result = Broyden(
        functions: ['2*x - y + z - 3', 'x + 3*y - 2*z - 1', 'x - y + 4*z - 9'],
        variables: ['x', 'y', 'z'],
        initialGuess: [0, 0, 0],
      ).solve();

      expect(result.converged, isTrue);
      expect(result.guesses.length, lessThanOrEqualTo(2));
      expectPoint(result.solution, [12 / 11, 17 / 11, 26 / 11]);
    });

    test('The line search makes it converge where Newton diverges', () {
      for (final x0 in [2.0, -5.0, 10.0]) {
        final result = Broyden(
          functions: ['atan(x)'],
          variables: ['x'],
          initialGuess: [x0],
        ).solve();

        expect(result.converged, isTrue, reason: 'x0 = $x0');
        expectPoint(result.solution, [0]);
      }

      final result = Broyden(
        functions: ['log(x)'],
        variables: ['x'],
        initialGuess: [3],
      ).solve();

      expect(result.converged, isTrue);
      expectPoint(result.solution, [1]);
    });

    test('Initial guess that already solves the system', () {
      final result = Broyden(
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
      final result = Broyden(
        functions: ['10*(y - x^2)', '1 - x'],
        variables: ['x', 'y'],
        initialGuess: [-1.2, 1],
        maxSteps: 2,
      ).solve();

      expect(result.converged, isFalse);
      expect(result.guesses.length, equals(2));
    });

    test('Stops at the maximum number of steps without a solution', () {
      // x^2 + 1 has no real roots
      final result = Broyden(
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
      // As in NewtonSystem, rounding errors keep the norm larger than the
      // tolerance, so the method stops when the step is small enough
      final result = Broyden(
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
        () => Broyden(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [-1, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is not finite', () {
      expect(
        () => Broyden(
          functions: ['sqrt(x) - 1', 'y'],
          variables: ['x', 'y'],
          initialGuess: [0, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is singular', () {
      expect(
        () => Broyden(
          functions: ['x^2 + y^2 - 1', 'x^2 + y^2 - 4'],
          variables: ['x', 'y'],
          initialGuess: [1, 1],
        ).solve(),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Object comparison', () {
      Broyden system({
        List<double> initialGuess = const [1, 2],
        int maxSteps = 100,
      }) => Broyden(
        functions: const ['x^2 - y', 'x + y'],
        variables: const ['x', 'y'],
        initialGuess: initialGuess,
        maxSteps: maxSteps,
      );

      expect(system(), equals(system()));
      expect(system().hashCode, equals(system().hashCode));
      expect(system(), isNot(system(initialGuess: [1, 3])));
      expect(system(), isNot(system(maxSteps: 10)));

      // Different algorithms are never equal
      final newton = NewtonSystem(
        functions: const ['x^2 - y', 'x + y'],
        variables: const ['x', 'y'],
        initialGuess: const [1, 2],
        maxSteps: 100,
      );
      expect(system() == newton, isFalse);
    });

    test('Making sure that toString works properly', () {
      final system = Broyden(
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
        final result = Broyden(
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
}
