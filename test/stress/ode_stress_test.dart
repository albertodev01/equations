import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

typedef _Build = OdeSolver Function(
  _Problem problem,
  double start,
  double end,
);

typedef _Problem = ({
  List<String> equations,
  List<String> variables,
  List<double> Function(double t) solution,
});

void main() {
  final problems = <_Problem>[
    (equations: ['-y'], variables: ['y'], solution: (t) => [math.exp(-t)]),
    (
      equations: ['v', '-x'],
      variables: ['x', 'v'],
      solution: (t) => [math.sin(t), math.cos(t)],
    ),
    (equations: ['cos(t)'], variables: ['y'], solution: (t) => [math.sin(t)]),
    (
      equations: ['y*(1-y)'],
      variables: ['y'],
      solution: (t) => [1 / (1 + 3 * math.exp(-t))],
    ),
    (
      equations: ['t*y'],
      variables: ['y'],
      solution: (t) => [math.exp(t * t / 2)],
    ),
  ];

  // The solvers and the largest error allowed with the default tolerances, or
  // with the given number of steps
  final solvers = <String, (double, _Build)>{
    'BogackiShampine': (
      1e-4,
      (problem, start, end) => BogackiShampine(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
      ),
    ),
    'RungeKuttaFehlberg': (
      1e-3,
      (problem, start, end) => RungeKuttaFehlberg(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
      ),
    ),
    'DormandPrince': (
      1e-4,
      (problem, start, end) => DormandPrince(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
      ),
    ),
    'Rosenbrock23': (
      1e-3,
      (problem, start, end) => Rosenbrock23(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
      ),
    ),
    'RungeKutta4': (
      1e-6,
      (problem, start, end) => RungeKutta4(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
      ),
    ),
    'Heun': (
      1e-3,
      (problem, start, end) => Heun(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
        steps: 200,
      ),
    ),
    'MidpointMethod': (
      1e-3,
      (problem, start, end) => MidpointMethod(
        equations: problem.equations,
        variables: problem.variables,
        initialValues: problem.solution(start),
        start: start,
        end: end,
        steps: 200,
      ),
    ),
  };

  for (final MapEntry(key: name, value: solver) in solvers.entries) {
    test('$name on random intervals, forwards and backwards', () {
      final (error, build) = solver;
      final generator = Generator(1);

      for (final problem in problems) {
        for (var i = 0; i < 15; ++i) {
          final start = generator.uniform(-1.5, 1.5);
          final length = generator.uniform(0.1, 1.5);
          final end = generator.boolean() ? start + length : start - length;
          final result = build(problem, start, end).solve();
          final reason = '${problem.equations} on [$start, $end]';

          expect(result.times.first, equals(start), reason: reason);
          expect(result.times.last, equals(end), reason: reason);

          // At the end and at random times, where the solution is interpolated
          for (var k = 0; k < 10; ++k) {
            final time = k == 0
                ? end
                : start + (end - start) * generator.uniform(0, 1);
            final expected = problem.solution(time);
            final actual = result.evaluateAt(time);

            for (var j = 0; j < expected.length; ++j) {
              expect(
                actual[j],
                closeTo(expected[j], error * (1 + expected[j].abs())),
                reason: '$reason at $time',
              );
            }
          }
        }
      }
    });
  }
}
