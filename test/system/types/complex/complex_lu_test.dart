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
  });
}
