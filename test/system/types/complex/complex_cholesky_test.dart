import 'dart:math';

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../real/solver_checks.dart';
import 'complex_solver_checks.dart';

void main() {
  group('ComplexCholeskySolver', () {
    test('Solves random systems that are not diagonally dominant', () {
      final random = Random(3);

      for (var n = 1; n <= 10; ++n) {
        final matrix = randomHpdMatrix(n, random);
        final x = randomComplexVector(n, random);
        final solver = ComplexCholeskySolver(
          matrix: matrix,
          knownValues: multiplyComplex(matrix, x),
        );

        expectComplexVectorClose(solver.solve(), x);
      }
    });

    test('Throws when the matrix is not Hermitian', () {
      final notHermitian = [
        // Symmetric, but not Hermitian
        complexMatrixOf([
          [c(4), c(1, 1)],
          [c(1, 1), c(3)],
        ]),
        complexMatrixOf([
          [c(4), c(9)],
          [c(1), c(3)],
        ]),
        // The diagonal is not real
        complexMatrixOf([
          [c(4, 1), c(1, 1)],
          [c(1, -1), c(3)],
        ]),
      ];

      for (final matrix in notHermitian) {
        expect(
          () => ComplexCholeskySolver(
            matrix: matrix,
            knownValues: [c(1), c(1)],
          ),
          throwsSolverException('Hermitian'),
        );
      }
    });

    test('Throws when the matrix is not positive-definite', () {
      final notPositiveDefinite = [
        complexMatrixOf([
          [c(-4), c(0)],
          [c(0), c(-3)],
        ]),
        // Indefinite: the eigenvalues are 3 and -1
        complexMatrixOf([
          [c(1), c(0, 2)],
          [c(0, -2), c(1)],
        ]),
        // Singular: the eigenvalues are 2 and 0
        complexMatrixOf([
          [c(1), c(0, 1)],
          [c(0, -1), c(1)],
        ]),
        // Nearly singular
        complexMatrixOf([
          [c(1), c(0, 1)],
          [c(0, -1), c(1 + 1e-12)],
        ]),
      ];

      for (final matrix in notPositiveDefinite) {
        final solver = ComplexCholeskySolver(
          matrix: matrix,
          knownValues: [c(1), c(1)],
        );

        expect(solver.solve, throwsSolverException());
      }
    });

    test('Accepts matrices that are Hermitian up to the precision', () {
      // ComplexMatrix.choleskyDecomposition only accepts an imaginary part of
      // 1e-12 on the diagonal, whatever the precision of the solver is.
      for (final (scale, error, precision) in [
        (1.0, 1e-11, 1e-10),
        (1e6, 1e-5, 1e-10),
        (1.0, 1e-6, 1e-5),
      ]) {
        final matrix = complexMatrixOf([
          [c(4 * scale, error), c(scale, scale + error)],
          [c(scale, -scale), c(3 * scale, -error)],
        ]);
        expect(matrix.isHermitian(), isFalse);

        final solver = ComplexCholeskySolver(
          matrix: matrix,
          knownValues: [c(3 * scale, scale), c(scale, 2 * scale)],
          precision: precision,
        );

        // The solution of the matrix without the errors
        expectComplexVectorClose(
          solver.solve(),
          [c(1), c(0, 1)],
          tolerance: 1e-14,
        );
      }
    });

    test('The precision sets the tolerance', () {
      expect(
        () => ComplexCholeskySolver(
          matrix: complexMatrixOf([
            [c(4), c(1, 1 + 1e-6)],
            [c(1, -1), c(3)],
          ]),
          knownValues: [c(1), c(1)],
        ),
        throwsSolverException('Hermitian'),
      );
    });
  });
}
