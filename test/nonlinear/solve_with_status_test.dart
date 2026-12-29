import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'root_finding_problems.dart';

typedef _Factory = NonLinear Function(
  String function, {
  int maxSteps,
  double tolerance,
});

/// The algorithms that need an interval containing the root.
Map<String, _Factory> _bracketing(double a, double b) => {
  'Bisection': (function, {maxSteps = 200, tolerance = 1e-10}) => Bisection(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'Brent': (function, {maxSteps = 200, tolerance = 1e-10}) => Brent(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'Chords': (function, {maxSteps = 200, tolerance = 1e-10}) => Chords(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'RegulaFalsi': (function, {maxSteps = 200, tolerance = 1e-10}) => RegulaFalsi(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'Ridders': (function, {maxSteps = 200, tolerance = 1e-10}) => Ridders(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
};

/// All the algorithms, where [a] is also the starting point of the open ones.
Map<String, _Factory> _all(double a, double b) => {
  ..._bracketing(a, b),
  'Newton': (function, {maxSteps = 200, tolerance = 1e-10}) => Newton(
    function: function,
    x0: a,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'Secant': (function, {maxSteps = 200, tolerance = 1e-10}) => Secant(
    function: function,
    a: a,
    b: b,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
  'Steffensen': (function, {maxSteps = 200, tolerance = 1e-10}) => Steffensen(
    function: function,
    x0: a,
    maxSteps: maxSteps,
    tolerance: tolerance,
  ),
};

/// A subclass that only overrides [solve], like the ones written before
/// [solveWithStatus] was added.
final class _Fixed extends NonLinear {
  const new(this.values, {super.function = 'x-2'})
    : super(tolerance: 1e-10, maxSteps: 10);

  final List<double> values;

  @override
  ({List<double> guesses, double convergence, double efficiency}) solve() =>
      (guesses: values, convergence: 1, efficiency: 2);
}

void main() {
  group('solveWithStatus', () {
    for (final MapEntry(key: name, value: build) in _all(1.3, 2).entries) {
      group(name, () {
        test('Converges to a root', () {
          final solver = build('x^2-2');
          final status = solver.solveWithStatus();

          expect(status.converged, isTrue);
          expect(status.guesses.last, closeTo(1.4142135623730951, 1e-9));
          expect(status.residual, lessThan(1e-8));
          expect(
            status.residual,
            equals(solver.evaluateOn(status.guesses.last).abs()),
          );
        });

        test('Has the same values as solve', () {
          for (final maxSteps in [1, 3, 200]) {
            final solver = build('x^3-x-2', maxSteps: maxSteps);
            final expected = solver.solve();
            final actual = solver.solveWithStatus();

            expect(actual.guesses, orderedEquals(expected.guesses));
            // Comparing strings because NaN is not equal to itself
            expect('${actual.convergence}', equals('${expected.convergence}'));
            expect('${actual.efficiency}', equals('${expected.efficiency}'));
          }
        });

        test("Doesn't converge when there aren't enough steps", () {
          final status = build('x^3-x-2', maxSteps: 2).solveWithStatus();

          expect(status.guesses, hasLength(2));
          expect(status.converged, isFalse);
          expect(status.residual, greaterThan(0));
        });

        test('Converges with exactly the steps it needs', () {
          final needed = build('x^3-x-2').solve().guesses.length;

          expect(
            build('x^3-x-2', maxSteps: needed).solveWithStatus().converged,
            isTrue,
          );
          expect(
            build('x^3-x-2', maxSteps: needed - 1).solveWithStatus().converged,
            isFalse,
          );
        });

        test('Converges when the starting point is a root', () {
          final status = build('x-1.3').solveWithStatus();

          expect(status.guesses, orderedEquals([1.3]));
          expect(status.converged, isTrue);
          expect(status.residual, isZero);
        });

        test('Throws the same exceptions as solve', () {
          expect(
            build('x^2-').solveWithStatus,
            throwsA(isA<ExpressionParserException>()),
          );
        });
      });
    }

    test('Large roots, where the tolerance is smaller than the precision', () {
      // Two consecutive doubles differ by about 1.2e-4 here
      final solvers = _bracketing(100_000_000_000, 3_000_000_000_000)
        ..remove('Chords');

      for (final MapEntry(key: name, value: build) in solvers.entries) {
        final status = build('x^2-10^24').solveWithStatus();

        expect(status.converged, isTrue, reason: name);
        expect(status.guesses.last / 1e12, closeTo(1, 1e-14), reason: name);
      }
    });

    test('Converging is not the same as finding a root', () {
      // The sign of 1/x changes at 0, but there is no root
      final status = const Bisection(
        function: '1/x',
        a: -1,
        b: 2,
      ).solveWithStatus();

      expect(status.converged, isTrue);
      expect(status.guesses.last, closeTo(0, 1e-9));
      expect(status.residual, greaterThan(1e9));
    });

    test('Without a root, the open methods run out of steps', () {
      final status = const Newton(
        function: 'x^2+1',
        x0: 0.7,
        maxSteps: 50,
      ).solveWithStatus();

      expect(status.converged, isFalse);
      expect(status.residual, greaterThanOrEqualTo(1));
    });

    test('An exact root at the last step counts as converged', () {
      // The loop stops before evaluating the function at the last guess
      final status = const Steffensen(
        function: 'x-2',
        x0: 1,
        maxSteps: 1,
      ).solveWithStatus();

      expect(status.guesses, orderedEquals([2]));
      expect(status.converged, isTrue);
    });

    test('No steps at all', () {
      final status = const Newton(
        function: 'x-2',
        x0: 1,
        maxSteps: 0,
      ).solveWithStatus();

      expect(status.guesses, isEmpty);
      expect(status.converged, isFalse);
      expect(status.residual, isNaN);
    });

    test('Bracketing algorithms converge on the test problems', () {
      for (final problem in bracketingProblems) {
        final solvers = _bracketing(problem.a, problem.b)..remove('Chords');

        for (final MapEntry(key: name, value: build) in solvers.entries) {
          // The function is almost flat around the root of APS 13, so this
          // algorithm uses all its steps
          final isSlow = name == 'RegulaFalsi' && problem.name == 'APS 13';

          expect(
            build(problem.function, maxSteps: 1000).solveWithStatus().converged,
            equals(!isSlow),
            reason: '$name on ${problem.name}',
          );
        }
      }
    });

    group('Subclasses that only override solve', () {
      test('Estimates whether the guesses converged', () {
        // The last two guesses are close
        expect(
          const _Fixed([1, 3, 3 + 1e-12]).solveWithStatus().converged,
          isTrue,
        );
        // Only the residual is small
        expect(
          const _Fixed([1, 2 + 1e-12]).solveWithStatus().converged,
          isTrue,
        );
        expect(const _Fixed([2]).solveWithStatus().converged, isTrue);
        // Neither
        expect(const _Fixed([1, 1.5]).solveWithStatus().converged, isFalse);
        expect(const _Fixed([1.5]).solveWithStatus().converged, isFalse);
      });

      test('Returns the values of solve and the residual', () {
        final status = const _Fixed([1, 1.5]).solveWithStatus();

        expect(status.guesses, orderedEquals([1, 1.5]));
        expect(status.convergence, equals(1));
        expect(status.efficiency, equals(2));
        expect(status.residual, equals(0.5));
      });

      test('No guesses', () {
        final status = const _Fixed([]).solveWithStatus();

        expect(status.converged, isFalse);
        expect(status.residual, isNaN);
      });
    });
  });
}
