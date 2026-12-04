import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';
import 'root_finding_problems.dart';

/// Returns whether [x] is a root of the function of [solver], without relying
/// on the solver: either `f(x)` is zero or `f` changes sign in
/// `[x - d, x + d]`, where `d = 1e-8 * max(1, |x|)`.
bool _isRoot(NonLinear solver, double x) {
  final fx = solver.evaluateOn(x);
  if (fx == 0) {
    return true;
  }

  final d = 1.0e-8 * math.max(1, x.abs());
  final lower = solver.evaluateOn(x - d);
  final upper = solver.evaluateOn(x + d);

  return (lower <= 0 && upper >= 0) || (lower >= 0 && upper <= 0);
}

/// The problems where [Chords] doesn't reach the root, even with 1000 steps.
const _chordsFailures = {
  'APS 2 (n = 1)',
  'APS 2 (n = 2)',
  'APS 2 (n = 3)',
  'APS 2 (n = 4)',
  'APS 2 (n = 5)',
  'APS 2 (n = 6)',
  'APS 2 (n = 7)',
  'APS 2 (n = 8)',
  'APS 2 (n = 9)',
  'APS 2 (n = 10)',
  'APS 3 (a = -40, b = -1)',
  'APS 3 (a = -100, b = -2)',
  'APS 3 (a = -200, b = -3)',
  'APS 4 (a = 0.2, n = 4)',
  'APS 4 (a = 0.2, n = 6)',
  'APS 4 (a = 0.2, n = 8)',
  'APS 4 (a = 0.2, n = 10)',
  'APS 4 (a = 0.2, n = 12)',
  'APS 4 (a = 1, n = 6)',
  'APS 4 (a = 1, n = 8)',
  'APS 4 (a = 1, n = 10)',
  'APS 4 (a = 1, n = 12)',
  'APS 4 (a = 1, n = 8, shifted)',
  'APS 4 (a = 1, n = 10, shifted)',
  'APS 4 (a = 1, n = 12, shifted)',
  'APS 4 (a = 1, n = 14, shifted)',
  'APS 10 (n = 15)',
  'APS 10 (n = 20)',
  'APS 13',
};

void main() {
  group('Alefeld, Potra and Shi test problems', () {
    test('There are 96 problems with a bracketed root', () {
      expect(bracketingProblems.length, equals(96));

      for (final problem in bracketingProblems) {
        final solver = Bisection(
          function: problem.function,
          a: problem.a,
          b: problem.b,
        );
        final fa = solver.evaluateOn(problem.a);
        final fb = solver.evaluateOn(problem.b);

        expect(fa.sign, isNot(equals(fb.sign)), reason: problem.name);
      }
    });

    for (final problem in bracketingProblems) {
      group(problem.name, () {
        void verify(NonLinear solver) {
          final guesses = solver.solve().guesses;

          // The algorithm stopped because it reached the tolerance
          expect(guesses.length, lessThan(solver.maxSteps));
          expect(_isRoot(solver, guesses.last), isTrue);
        }

        test('Bisection', () {
          verify(
            Bisection(function: problem.function, a: problem.a, b: problem.b),
          );
        });

        test('Brent', () {
          verify(
            Brent(function: problem.function, a: problem.a, b: problem.b),
          );
        });

        test('Ridders', () {
          verify(
            Ridders(function: problem.function, a: problem.a, b: problem.b),
          );
        });

        // The Illinois variant needs up to 465 steps on these problems
        test('RegulaFalsi', () {
          final solver = RegulaFalsi(
            function: problem.function,
            a: problem.a,
            b: problem.b,
            maxSteps: 1000,
          );

          if (problem.name == 'APS 13') {
            expect(solver.solve().guesses.length, equals(solver.maxSteps));
          } else {
            verify(solver);
          }
        });

        test('Chords', () {
          final solver = Chords(
            function: problem.function,
            a: problem.a,
            b: problem.b,
            maxSteps: 1000,
          );
          final x = solver.solve().guesses.last;

          expect(
            _isRoot(solver, x),
            equals(!_chordsFailures.contains(problem.name)),
          );
        });
      });
    }
  });

  group('Test problems for the open methods', () {
    test('The roots are correct', () {
      for (final problem in openProblems) {
        expect(
          Newton(
            function: problem.function,
            x0: problem.x0,
          ).evaluateOn(problem.root),
          const MoreOrLessEquals(0),
          reason: problem.name,
        );
      }
    });

    for (final problem in openProblems) {
      group(problem.name, () {
        void verify(NonLinear solver) {
          final guesses = solver.solve().guesses;

          expect(guesses.length, lessThan(solver.maxSteps));
          expect(
            guesses.last,
            MoreOrLessEquals(
              problem.root,
              precision: 1.0e-8 * math.max(1, problem.root.abs()),
            ),
          );
        }

        test('Newton', () {
          verify(Newton(function: problem.function, x0: problem.x0));
        });

        test('Secant', () {
          verify(
            Secant(function: problem.function, a: problem.x0, b: problem.x1),
          );
        });

        test('Steffensen', () {
          final solver = Steffensen(
            function: problem.function,
            x0: problem.x0,
            maxSteps: 1000,
          );

          if (problem.name == 'e^(x^2 + 7x - 30) - 1') {
            // f(3.5 + f(3.5)) = f(857.5) overflows
            expect(solver.solve, throwsA(isA<NonlinearException>()));
          } else {
            verify(solver);
          }
        });
      });
    }
  });
}
