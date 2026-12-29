import 'dart:math';

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../real/solver_checks.dart';
import 'complex_solver_checks.dart';

void main() {
  // A Hermitian positive-definite and strictly diagonally dominant matrix, so
  // every solver accepts it.
  final hermitian = complexMatrixOf([
    [c(4), c(1, 1)],
    [c(1, -1), c(3)],
  ]);

  group('All complex solvers', () {
    for (final MapEntry(key: name, value: build) in allComplexSolvers.entries) {
      group(name, () {
        test('Smoke test', () {
          final knownValues = [c(3, 1), c(1, 2)];
          final solver = build(hermitian, knownValues);

          expect(solver.matrix, equals(hermitian));
          expect(solver.knownValues, orderedEquals(knownValues));
          expect(solver.precision, equals(1.0e-10));
          expect(solver.size, equals(2));
          expect(solver.determinant(), equals(c(10)));
          expect(solver.hasSolution(), isTrue);
          expect(solver.toString(), equals(hermitian.toString()));
          expect(
            solver.toStringAugmented(),
            equals('[4, 1 + 1i | 3 + 1i]\n[1 - 1i, 3 | 1 + 2i]'),
          );
          expectComplexVectorClose(solver.solve(), [c(1), c(0, 1)]);
        });

        test('Rejects non-square matrices', () {
          expect(
            () => build(
              complexMatrixOf([
                [c(1), c(2), c(3)],
                [c(4), c(5), c(6)],
              ]),
              [c(1), c(2)],
            ),
            throwsSolverException('square'),
          );
        });

        test('Rejects known values of the wrong length', () {
          expect(
            () => build(hermitian, [c(1)]),
            throwsSolverException('size'),
          );
          expect(
            () => build(hermitian, [c(1), c(2), c(3)]),
            throwsSolverException('size'),
          );
        });

        test('Rejects NaN and infinite values in either part', () {
          for (final value in [double.nan, double.infinity, -double.infinity]) {
            for (final invalid in [c(value), c(1, value)]) {
              expect(
                () => build(
                  complexMatrixOf([
                    [c(4), invalid],
                    [invalid, c(3)],
                  ]),
                  [c(1), c(2)],
                ),
                throwsSolverException('finite'),
                reason: 'matrix value: $invalid',
              );
              expect(
                () => build(hermitian, [c(1), invalid]),
                throwsSolverException('finite'),
                reason: 'known value: $invalid',
              );
            }
          }
        });

        test('Rejects negative, NaN and infinite precisions', () {
          for (final precision in [-1e-10, double.nan, double.infinity]) {
            expect(
              () => build(hermitian, [c(1), c(2)], precision: precision),
              throwsSolverException('precision'),
              reason: 'precision: $precision',
            );
          }
        });

        test('Solves random Hermitian positive-definite systems', () {
          final random = Random(name.length);

          for (var n = 1; n <= 10; ++n) {
            final matrix = randomDominantHpdMatrix(n, random);
            final x = randomComplexVector(n, random);
            final knownValues = multiplyComplex(matrix, x);
            final solver = build(matrix, knownValues);

            final solution = solver.solve();
            expectComplexVectorClose(solution, x);
            expectComplexVectorClose(
              solution,
              solveAsRealSystem(matrix, knownValues),
            );
            expect(solver.computeResidualNorm(solution), lessThan(1e-6));
          }
        });

        test('Gives the results of the real solver with real values', () {
          final random = Random(name.length);

          for (var n = 1; n <= 10; ++n) {
            final matrix = randomDominantSpdMatrix(n, random);
            final knownValues = randomVector(n, random);
            final real = allSolvers[name]!(matrix, knownValues);
            final complex = build(
              toComplexMatrix(matrix),
              toComplex(knownValues),
            );

            final solution = complex.solve();
            expect(solution.every((value) => value.imaginary == 0), isTrue);
            expectVectorClose(
              solution.map((value) => value.real).toList(),
              real.solve(),
              tolerance: 1e-13,
            );
            expect(
              (complex.determinant().real - real.determinant()).abs(),
              lessThanOrEqualTo(1e-12 * real.determinant().abs()),
            );
          }
        });

        test('Solves systems with huge and tiny elements', () {
          final x = [c(1, -1), c(-2, 3)];

          for (final scale in [1e-150, 1e-20, 1e20, 1e150]) {
            final matrix = ComplexMatrix.fromFlattenedData(
              rows: 2,
              columns: 2,
              data: hermitian.flattenData
                  .map((v) => c(v.real * scale, v.imaginary * scale))
                  .toList(),
            );

            expectComplexVectorClose(
              build(matrix, multiplyComplex(matrix, x)).solve(),
              x,
            );
          }
        });

        test("Doesn't modify its inputs and is repeatable", () {
          final knownValues = [c(3, 1), c(1, 2)];
          final solver = build(hermitian, knownValues);
          final before = hermitian.toList();

          final first = solver.solve();
          final copy = List<Complex>.of(first);
          first[0] = c(1000);

          expect(solver.solve(), orderedEquals(copy));
          expect(knownValues, orderedEquals([c(3, 1), c(1, 2)]));
          expect(hermitian.flattenData, orderedEquals(before));
        });

        test('Is equal only to solvers of the same type', () {
          final knownValues = [c(1), c(2, 1)];
          final solver = build(hermitian, knownValues);
          final same = build(hermitian, [c(1), c(2, 1)]);

          expect(solver, equals(solver));
          expect(solver, equals(same));
          expect(solver.hashCode, equals(same.hashCode));
          expect(solver, isNot(equals(build(hermitian, [c(1), c(2)]))));
          expect(
            solver,
            isNot(equals(build(hermitian, knownValues, precision: 1e-6))),
          );

          for (final MapEntry(key: otherName, value: other)
              in allComplexSolvers.entries) {
            if (otherName != name) {
              expect(solver, isNot(equals(other(hermitian, knownValues))));
            }
          }
        });
      });
    }
  });

  group('General direct solvers', () {
    final matrix = complexMatrixOf([
      [c(2, 1), c(1), c(0, -1)],
      [c(1), c(3, -1), c(2)],
      [c(0), c(0, 2), c(4)],
    ]);

    for (final MapEntry(key: name, value: build)
        in complexGeneralDirectSolvers.entries) {
      group(name, () {
        test('Solves a system with a known solution', () {
          final solver = build(matrix, [c(1, 4), c(9, -8), c(2, -2)]);
          final solution = solver.solve();

          expectComplexVectorClose(
            solution,
            [c(1, 2), c(3, -1), c(0, -2)],
            tolerance: 1e-14,
          );
          expect(solver.determinant(), equals(c(30, -4)));
          expect(solver.computeResidualNorm(solution), lessThan(1e-13));
        });

        test('Solves random systems', () {
          final random = Random(7);

          for (var n = 1; n <= 12; ++n) {
            final matrix = randomComplexMatrix(n, random);
            final x = randomComplexVector(n, random);
            final knownValues = multiplyComplex(matrix, x);

            final solution = build(matrix, knownValues).solve();
            expectComplexVectorClose(solution, x);
            expectComplexVectorClose(
              solution,
              solveAsRealSystem(matrix, knownValues),
            );
          }
        });

        test('Pivots when a diagonal element is zero', () {
          final solver = build(
            complexMatrixOf([
              [c(0), c(0), c(0, 4)],
              [c(3), c(1), c(0)],
              [c(0), c(0, 2), c(1)],
            ]),
            [c(0, 4), c(4), c(1, 2)],
          );

          expectComplexVectorClose(
            solver.solve(),
            [c(1), c(1), c(1)],
            tolerance: 1e-14,
          );
        });

        test('Chooses the pivot with the largest modulus', () {
          // The real parts alone would choose the tiny pivot of the first row
          final solver = build(
            complexMatrixOf([
              [c(1e-14), c(1)],
              [c(0, 1), c(1)],
            ]),
            [c(1), c(1, 1)],
            precision: 1e-16,
          );

          expectComplexVectorClose(
            solver.solve(),
            [c(1), c(1)],
            tolerance: 1e-13,
          );
        });

        test('Throws when the matrix is singular', () {
          final singular = [
            complexMatrixOf([
              [c(0), c(0)],
              [c(0), c(0)],
            ]),
            // The second row is the first one times i
            complexMatrixOf([
              [c(1, 1), c(2)],
              [c(-1, 1), c(0, 2)],
            ]),
            // The determinant is not exactly zero because of rounding
            complexMatrixOf([
              [c(0.1, 0.1), c(0.2, 0.2), c(0.3, 0.3)],
              [c(0.4), c(0.5), c(0.6)],
              [c(0.7, 0.7), c(0.8, 0.8), c(0.9, 0.9)],
            ]),
          ];

          for (final matrix in singular) {
            final solver = build(
              matrix,
              List<Complex>.filled(matrix.rowCount, c(1)),
            );

            expect(solver.solve, throwsSolverException('singular'));
          }
          expect(build(singular[1], [c(1), c(1)]).hasSolution(), isFalse);
        });
      });
    }
  });

  group('Residual norm', () {
    test('Uses the moduli of the residuals', () {
      final solver = ComplexGaussianElimination(
        matrix: ComplexMatrix(rows: 2, columns: 2, identity: true),
        knownValues: [c(0), c(0)],
      );

      // sqrt(|3 + 4i|^2 + |12i|^2)
      expect(solver.computeResidualNorm([c(3, 4), c(0, 12)]), equals(13));
      expect(solver.computeResidualNorm([c(0), c(0)]), equals(0));
      expect(
        solver.computeResidualNorm([c(3e200, 4e200), c(0, 12e200)]),
        closeTo(13e200, 1e187),
      );
    });

    test('Rejects solutions of the wrong length', () {
      final solver = ComplexLUSolver(
        matrix: hermitian,
        knownValues: [c(1), c(1)],
      );

      expect(
        () => solver.computeResidualNorm([c(1)]),
        throwsSolverException('size'),
      );
    });
  });

  test('Diagonal dominance compares the moduli', () {
    // |3 + 4i| = 5
    expect(
      ComplexSystemSolver.isDiagonallyDominant(
        complexMatrixOf([
          [c(3, 4), c(0, 5)],
          [c(1), c(0, -2)],
        ]),
      ),
      isTrue,
    );
    expect(
      ComplexSystemSolver.isDiagonallyDominant(
        complexMatrixOf([
          [c(3, 4), c(4, 4)],
          [c(1), c(0, -2)],
        ]),
      ),
      isFalse,
    );
  });
}
