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

        test('Solves systems close to the limits of a double', () {
          // The squares of these elements overflow or underflow, so their
          // moduli and quotients can't be computed with the naive formulas
          final x = [c(1, -1), c(-0.5, 0.25)];

          for (final exponent in [-1000, -800, 800, 1000]) {
            final scale = c(pow(2.0, exponent).toDouble());
            final matrix = scaleComplex(hermitian, scale);

            expectComplexVectorClose(
              build(matrix, multiplyComplex(matrix, x)).solve(),
              x,
            );
          }
        });

        test('Solves 1x1 systems', () {
          final solver = build(
            complexMatrixOf([
              [c(4)],
            ]),
            [c(2, -8)],
          );

          expectComplexVectorClose(
            solver.solve(),
            [c(0.5, -2)],
            tolerance: 1e-9,
          );
          expect(solver.toString(), equals('[4]'));
          expect(solver.toStringAugmented(), equals('[4 | 2 - 8i]'));
        });

        test('Returns zero when the known values are zero', () {
          final solution = build(hermitian, [c(0), c(0)]).solve();

          expect(solution, everyElement(equals(const Complex.zero())));
        });

        test('Conjugating the system conjugates the solution', () {
          final random = Random(21);

          for (var n = 1; n <= 6; ++n) {
            final matrix = randomDominantHpdMatrix(n, random);
            final knownValues = randomComplexVector(n, random);
            final conjugate = build(
              matrix.transpose(),
              knownValues.map((value) => value.conjugate()).toList(),
            );

            // The transpose of a Hermitian matrix is also its conjugate
            expectComplexVectorClose(
              conjugate.solve(),
              build(
                matrix,
                knownValues,
              ).solve().map((value) => value.conjugate()).toList(),
            );
          }
        });

        test('Multiplying the known values by i rotates the solution', () {
          final random = Random(22);

          for (var n = 1; n <= 6; ++n) {
            final matrix = randomDominantHpdMatrix(n, random);
            final knownValues = randomComplexVector(n, random);
            final rotated = build(
              matrix,
              knownValues.map((value) => value * c(0, 1)).toList(),
            );

            expectComplexVectorClose(
              rotated.solve(),
              build(
                matrix,
                knownValues,
              ).solve().map((value) => value * c(0, 1)).toList(),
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
            isNot(equals(build(hermitian.transpose(), knownValues))),
          );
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

    test('All solvers agree on the same systems', () {
      final random = Random(42);

      for (var n = 2; n <= 8; ++n) {
        final matrix = randomDominantHpdMatrix(n, random);
        final knownValues = randomComplexVector(n, random);
        final reference = solveAsRealSystem(matrix, knownValues);

        for (final build in allComplexSolvers.values) {
          expectComplexVectorClose(
            build(matrix, knownValues).solve(),
            reference,
            tolerance: 1e-9,
          );
        }
      }
    });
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

        test('Solves triangular systems', () {
          final upper = build(
            complexMatrixOf([
              [c(0, 2), c(1), c(1, -1)],
              [c(0), c(3), c(0, 2)],
              [c(0), c(0), c(1, 1)],
            ]),
            [c(2, 1), c(3, 2), c(1, 1)],
          );
          final lower = build(
            complexMatrixOf([
              [c(0, 2), c(0), c(0)],
              [c(1), c(3), c(0)],
              [c(1, -1), c(0, 2), c(1, 1)],
            ]),
            [c(0, 2), c(4), c(2, 2)],
          );
          final ones = [c(1), c(1), c(1)];

          expectComplexVectorClose(upper.solve(), ones, tolerance: 1e-14);
          expectComplexVectorClose(lower.solve(), ones, tolerance: 1e-14);
        });

        test('Solves purely imaginary systems', () {
          // (iA)x = ib has the same solution as the real system Ax = b
          final random = Random(23);

          for (var n = 1; n <= 8; ++n) {
            final real = randomMatrix(n, random);
            final knownValues = randomVector(n, random);
            final solution = build(
              scaleComplex(toComplexMatrix(real), c(0, 1)),
              knownValues.map((value) => c(0, value)).toList(),
            ).solve();

            expectComplexVectorClose(
              solution,
              toComplex(
                LUSolver(matrix: real, knownValues: knownValues).solve(),
              ),
              tolerance: 1e-9,
            );
          }
        });

        test('Inverts the discrete Fourier transform', () {
          final random = Random(24);

          for (final n in [2, 3, 4, 7, 8, 16]) {
            final matrix = fourierMatrix(n);
            final knownValues = randomComplexVector(n, random);

            // All the elements have the same modulus, so many pivots are tied
            expectComplexVectorClose(
              build(matrix, knownValues).solve(),
              multiplyComplex(
                matrix.conjugateTranspose(),
                knownValues,
              ).map((value) => value / c(n.toDouble())).toList(),
              tolerance: 1e-12,
            );
          }
        });

        test("Doesn't require a Hermitian positive-definite matrix", () {
          final matrices = [
            // Hermitian but indefinite, with a zero diagonal
            complexMatrixOf([
              [c(0), c(0, 1)],
              [c(0, -1), c(0)],
            ]),
            // Symmetric, but not Hermitian
            complexMatrixOf([
              [c(1, 1), c(2, 3)],
              [c(2, 3), c(0, -1)],
            ]),
            // Skew-Hermitian
            complexMatrixOf([
              [c(0, 2), c(1, 1)],
              [c(-1, 1), c(0, -3)],
            ]),
          ];
          final x = [c(1, 2), c(-3, 0.5)];

          for (final matrix in matrices) {
            expectComplexVectorClose(
              build(matrix, multiplyComplex(matrix, x)).solve(),
              x,
              tolerance: 1e-14,
            );
          }
        });

        test('Is backward stable with ill-conditioned matrices', () {
          // It has the same condition number as the Hilbert matrix (~1.5e7)
          final phases = List<Complex>.generate(
            6,
            (k) => Complex(cos(k.toDouble()), sin(k.toDouble())),
          );
          final matrix = withPhases(hilbertMatrix(6), phases);
          final solver = build(matrix, multiplyComplex(matrix, phases));

          final solution = solver.solve();
          expectSmallComplexResidual(solver, solution);
          expectComplexVectorClose(solution, phases, tolerance: 1e-6);
        });

        test('Solves systems whose determinant underflows to zero', () {
          final solver = build(
            scaleComplex(
              ComplexMatrix(rows: 5, columns: 5, identity: true),
              c(0, 1e-70),
            ),
            List<Complex>.filled(5, c(1e-70)),
          );

          expect(solver.determinant(), equals(const Complex.zero()));
          expectComplexVectorClose(
            solver.solve(),
            List<Complex>.filled(5, c(0, -1)),
            tolerance: 1e-14,
          );
        });

        test('Detects exact zero pivots even with a zero precision', () {
          final singular = [
            // The second row is the first one times i
            complexMatrixOf([
              [c(1), c(0, 1)],
              [c(0, 1), c(-1)],
            ]),
            // Only the last pivot is zero
            complexMatrixOf([
              [c(1), c(0), c(0)],
              [c(0), c(0, 1), c(0)],
              [c(1), c(0, 1), c(0)],
            ]),
          ];

          for (final matrix in singular) {
            final solver = build(
              matrix,
              List<Complex>.filled(matrix.rowCount, c(1)),
              precision: 0,
            );

            expect(solver.solve, throwsSolverException('singular'));
          }
        });

        test('Uses the precision to detect nearly singular matrices', () {
          final matrix = complexMatrixOf([
            [c(1), c(0, 1)],
            [c(0, 1), c(-1, 1e-12)],
          ]);
          final knownValues = multiplyComplex(matrix, [c(1), c(1)]);

          expect(
            build(matrix, knownValues).solve,
            throwsSolverException('singular'),
          );

          final solver = build(matrix, knownValues, precision: 1e-14);
          expectSmallComplexResidual(solver, solver.solve());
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

    test("Doesn't underflow, and propagates NaN and infinite values", () {
      final solver = ComplexGaussianElimination(
        matrix: ComplexMatrix(rows: 2, columns: 2, identity: true),
        knownValues: [c(0), c(0)],
      );

      expect(
        solver.computeResidualNorm([c(3e-200, 4e-200), c(0, 12e-200)]),
        closeTo(13e-200, 1e-213),
      );
      expect(solver.computeResidualNorm([c(0, double.nan), c(0)]), isNaN);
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

  test('Weak diagonal dominance is enough', () {
    // Each modulus on the diagonal is equal to the sum of the others
    expect(
      ComplexSystemSolver.isDiagonallyDominant(
        complexMatrixOf([
          [c(3, 4), c(0, 5)],
          [c(-2), c(0, 2)],
        ]),
      ),
      isTrue,
    );
    expect(
      ComplexSystemSolver.isDiagonallyDominant(
        complexMatrixOf([
          [c(0)],
        ]),
      ),
      isTrue,
    );

    // Only the last row isn't dominant
    expect(
      ComplexSystemSolver.isDiagonallyDominant(
        complexMatrixOf([
          [c(0, 3), c(1), c(0, 1)],
          [c(1), c(-3), c(0, 1)],
          [c(1), c(0, 1), c(1)],
        ]),
      ),
      isFalse,
    );
  });
}
