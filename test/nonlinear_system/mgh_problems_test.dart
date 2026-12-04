import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';
import 'mgh_problems.dart';

/// What a solver is expected to do on a test problem.
enum Outcome {
  /// The solver converges to a solution.
  converges,

  /// The solver throws a [NonlinearSystemException], because it reaches a
  /// point where it cannot continue (a local minimum of the norm or a singular
  /// Jacobian matrix).
  throws,
}

/// The expected outcome of [NewtonSystem], [Broyden] and [LevenbergMarquardt]
/// on each problem, from its standard initial guess.
const _expected =
    <String, ({Outcome newton, Outcome broyden, Outcome levenbergMarquardt})>{
      'Rosenbrock': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Freudenstein-Roth': (
        newton: Outcome.throws,
        broyden: Outcome.throws,
        levenbergMarquardt: Outcome.throws,
      ),
      'Powell badly scaled': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Helical valley': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Powell singular': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Wood': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Chebyquad (n = 5)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Brown almost-linear (n = 10)': (
        newton: Outcome.throws,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Discrete boundary value (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Discrete integral equation (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Trigonometric (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.throws,
      ),
      'Variably dimensioned (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Broyden tridiagonal (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
      'Broyden banded (n = 10)': (
        newton: Outcome.converges,
        broyden: Outcome.converges,
        levenbergMarquardt: Outcome.converges,
      ),
    };

const _maxSteps = 200;

/// Checks that [solver] has the [expected] outcome on [problem].
void _verify(
  MghProblem problem,
  NonLinearSystem solver,
  Outcome expected,
) {
  if (expected == Outcome.throws) {
    expect(solver.solve, throwsA(isA<NonlinearSystemException>()));
    return;
  }

  final result = solver.solve();

  expect(result.converged, isTrue);

  // The norm is computed again instead of using the residual of the result
  final norm = math.sqrt(
    solver
        .evaluateOn(result.solution)
        .fold<double>(0, (sum, value) => sum + value * value),
  );
  expect(norm, lessThanOrEqualTo(1.0e-9));

  final solution = problem.solution;
  if (solution != null) {
    final precision = switch (problem) {
      powellSingular => 1.0e-4,
      powellBadlyScaled => 1.0e-6,
      _ => 1.0e-8,
    };

    for (var i = 0; i < solution.length; i++) {
      expect(
        result.solution[i],
        MoreOrLessEquals(solution[i], precision: precision),
        reason: 'Item $i',
      );
    }
  }
}

void main() {
  group('Moré, Garbow and Hillstrom test problems', () {
    test('Every problem has an expected outcome', () {
      expect(
        mghProblems.map((problem) => problem.name),
        unorderedEquals(_expected.keys),
      );
    });

    test('The known solutions solve the problems', () {
      for (final problem in mghProblems) {
        final solution = problem.solution;
        if (solution == null) {
          continue;
        }

        final values = NewtonSystem(
          functions: problem.functions,
          variables: problem.variables,
          initialGuess: problem.initialGuess,
        ).evaluateOn(solution);

        for (final value in values) {
          expect(
            value,
            const MoreOrLessEquals(0, precision: 1.0e-13),
            reason: problem.name,
          );
        }
      }
    });

    for (final problem in mghProblems) {
      group(problem.name, () {
        final expected = _expected[problem.name]!;

        test('NewtonSystem', () {
          _verify(
            problem,
            NewtonSystem(
              functions: problem.functions,
              variables: problem.variables,
              initialGuess: problem.initialGuess,
              maxSteps: _maxSteps,
            ),
            expected.newton,
          );
        });

        test('Broyden', () {
          _verify(
            problem,
            Broyden(
              functions: problem.functions,
              variables: problem.variables,
              initialGuess: problem.initialGuess,
              maxSteps: _maxSteps,
            ),
            expected.broyden,
          );
        });

        test('LevenbergMarquardt', () {
          _verify(
            problem,
            LevenbergMarquardt(
              functions: problem.functions,
              variables: problem.variables,
              initialGuess: problem.initialGuess,
              maxSteps: _maxSteps,
            ),
            expected.levenbergMarquardt,
          );
        });
      });
    }
  });
}
