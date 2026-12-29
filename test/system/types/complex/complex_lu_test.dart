import 'dart:math';

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../real/solver_checks.dart';
import 'complex_solver_checks.dart';

void main() {
  group('ComplexLUSolver.solveFor', () {
    test('Matches ComplexGaussianElimination for many known values', () {
      final random = Random(5);
      final matrix = randomComplexMatrix(5, random);
      final solver = ComplexLUSolver(
        matrix: matrix,
        knownValues: randomComplexVector(5, random),
      );

      for (var i = 0; i < 10; ++i) {
        final knownValues = randomComplexVector(5, random);

        expectComplexVectorClose(
          solver.solveFor(knownValues),
          ComplexGaussianElimination(
            matrix: matrix,
            knownValues: knownValues,
          ).solve(),
          tolerance: 1e-11,
        );
      }
    });

    test('Rejects invalid known values', () {
      final solver = ComplexLUSolver(
        matrix: ComplexMatrix(rows: 2, columns: 2, identity: true),
        knownValues: [c(1), c(1)],
      );

      expect(() => solver.solveFor([c(1)]), throwsSolverException('size'));
      expect(
        () => solver.solveFor([c(1), c(0, double.nan)]),
        throwsSolverException('finite'),
      );
    });

    test('Keeps throwing when the matrix is singular', () {
      final solver = ComplexLUSolver(
        matrix: complexMatrixOf([
          [c(1), c(0, 1)],
          [c(0, 1), c(-1)],
        ]),
        knownValues: [c(1), c(1)],
      );

      expect(solver.solve, throwsSolverException('singular'));
      expect(
        () => solver.solveFor([c(1), c(2)]),
        throwsSolverException('singular'),
      );
    });

    test('Computes the inverse, one column at a time', () {
      final matrix = randomComplexMatrix(5, Random(26));
      final identity = ComplexMatrix(rows: 5, columns: 5, identity: true);
      final inverse = matrix.inverse();
      final solver = ComplexLUSolver(
        matrix: matrix,
        knownValues: List<Complex>.filled(5, c(1)),
      );

      for (var j = 0; j < 5; ++j) {
        expectComplexVectorClose(
          solver.solveFor([for (var i = 0; i < 5; ++i) identity(i, j)]),
          [for (var i = 0; i < 5; ++i) inverse(i, j)],
          tolerance: 1e-11,
        );
      }
    });

    test('Works before solve and does not change the inputs', () {
      final knownValues = [c(1, 1), c(0, 2)];
      final other = [c(0, 4), c(6)];
      final solver = ComplexLUSolver(
        matrix: complexMatrixOf([
          [c(0), c(0, 2)],
          [c(1, 1), c(0)],
        ]),
        knownValues: knownValues,
      );

      expectComplexVectorClose(
        solver.solveFor(other),
        [c(3, -3), c(2)],
        tolerance: 1e-14,
      );
      expectComplexVectorClose(
        solver.solve(),
        [c(1, 1), c(0.5, -0.5)],
        tolerance: 1e-14,
      );
      expect(other, orderedEquals([c(0, 4), c(6)]));
      expect(solver.knownValues, orderedEquals([c(1, 1), c(0, 2)]));
    });
  });
}
