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

    test('Solves diagonal systems', () {
      final solver = ComplexCholeskySolver(
        matrix: complexMatrixOf([
          [c(4), c(0), c(0)],
          [c(0), c(9), c(0)],
          [c(0), c(0), c(0.25)],
        ]),
        knownValues: [c(8, 4), c(0, -9), c(1)],
      );

      expectComplexVectorClose(
        solver.solve(),
        [c(2, 1), c(0, -1), c(4)],
        tolerance: 1e-14,
      );
    });

    test('Throws with a positive diagonal if the matrix is indefinite', () {
      // Only the leading 2x2 block is indefinite
      final solver = ComplexCholeskySolver(
        matrix: complexMatrixOf([
          [c(1), c(1, 1), c(0)],
          [c(1, -1), c(1), c(0)],
          [c(0), c(0), c(5)],
        ]),
        knownValues: [c(1), c(1), c(1)],
      );

      expect(solver.solve, throwsSolverException());
    });

    test('Is backward stable with ill-conditioned matrices', () {
      final phases = List<Complex>.generate(
        6,
        (k) => Complex(cos(k.toDouble()), sin(k.toDouble())),
      );
      final matrix = withPhases(hilbertMatrix(6), phases);
      final solver = ComplexCholeskySolver(
        matrix: matrix,
        knownValues: multiplyComplex(matrix, phases),
      );

      final solution = solver.solve();
      expectSmallComplexResidual(solver, solution);
      expectComplexVectorClose(solution, phases, tolerance: 1e-6);
    });

    test('Solves the normal equations of a non-Hermitian system', () {
      // If Ax = b, then (A^H A)x = A^H b and A^H A is Hermitian
      final random = Random(25);

      for (var n = 1; n <= 6; ++n) {
        final matrix = withDominantDiagonal(
          randomComplexMatrix(n, random),
          random,
          phase: () => 2 * pi * random.nextDouble(),
        );
        final adjoint = matrix.conjugateTranspose();
        final knownValues = randomComplexVector(n, random);

        expectComplexVectorClose(
          ComplexCholeskySolver(
            matrix: adjoint * matrix,
            knownValues: multiplyComplex(adjoint, knownValues),
          ).solve(),
          ComplexGaussianElimination(
            matrix: matrix,
            knownValues: knownValues,
          ).solve(),
        );
      }
    });
  });
}
