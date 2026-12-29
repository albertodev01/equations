import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'solver_checks.dart';

typedef _Steps = ({List<List<double>> steps, bool converged});

/// Builds an iterative solver and returns it with its `solveWithSteps` method.
typedef _Factory = (SystemSolver, _Steps Function()) Function(
  RealMatrix matrix,
  List<double> knownValues, {
  List<double>? x0,
  int maxSteps,
});

final _solvers = <String, _Factory>{
  'JacobiSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = JacobiSolver(
      matrix: matrix,
      knownValues: knownValues,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
  'GaussSeidelSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = GaussSeidelSolver(
      matrix: matrix,
      knownValues: knownValues,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
  'SORSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = SORSolver(
      matrix: matrix,
      knownValues: knownValues,
      w: 1.1,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
};

void main() {
  final matrix = matrixOf([
    [4, 1, 0],
    [1, 5, 2],
    [0, 2, 6],
  ]);
  const knownValues = <double>[1, 2, 3];

  group('solveWithSteps', () {
    for (final MapEntry(key: name, value: build) in _solvers.entries) {
      group(name, () {
        test('The last step is the solution', () {
          final (solver, solveWithSteps) = build(matrix, knownValues);
          final (:steps, :converged) = solveWithSteps();

          expect(converged, isTrue);
          expect(steps.last, orderedEquals(solver.solve()));

          // One step less is not enough to converge
          expect(
            build(matrix, knownValues, maxSteps: steps.length - 1).$1.solve,
            throwsSolverException('did not converge'),
          );
        });

        test('Each step continues from the previous one', () {
          var x0 = <double>[1, 1, 1];
          final steps = build(matrix, knownValues, x0: x0).$2().steps;

          for (final step in steps) {
            final next = build(matrix, knownValues, x0: x0, maxSteps: 1).$2;
            expect(next().steps.single, orderedEquals(step));
            x0 = step;
          }
        });

        test("Doesn't throw when maxSteps is reached", () {
          final result = build(matrix, knownValues, maxSteps: 2).$2();

          expect(result.converged, isFalse);
          expect(result.steps, hasLength(2));
        });

        test("Doesn't throw when the method diverges", () {
          final divergent = matrixOf([
            [1, 5],
            [4, 1],
          ]);
          final (solver, solveWithSteps) = build(divergent, [1, 1]);
          final (:steps, :converged) = solveWithSteps();

          expect(solver.solve, throwsSolverException('diverged'));
          expect(converged, isFalse);
          expect(steps, isNotEmpty);
          expect(steps.length, lessThan(1000));
          expect(steps.expand((x) => x).every((v) => v.isFinite), isTrue);
        });
      });
    }

    test('The first steps of the Jacobi method', () {
      final solver = JacobiSolver(
        matrix: matrixOf([
          [4, 1],
          [1, 2],
        ]),
        knownValues: [4, 4],
        maxSteps: 2,
      );

      expect(
        solver.solveWithSteps().steps,
        equals([
          [1.0, 2.0],
          [0.5, 1.5],
        ]),
      );
    });
  });
}
