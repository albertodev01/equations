import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'test_matrices.dart';
import 'utils/decompositions/decomposition_checks.dart';

/// The largest absolute value of the items of a real [matrix].
double _maxAbs(RealMatrix matrix) =>
    matrix.flattenData.fold<double>(0, (m, value) => math.max(m, value.abs()));

/// The infinity norm (largest absolute row sum) of a real [matrix].
double _normInf(RealMatrix matrix) => List.generate(
  matrix.rowCount,
  (i) => List.generate(
    matrix.columnCount,
    (j) => matrix(i, j).abs(),
  ).fold<double>(0, (sum, value) => sum + value),
).fold<double>(0, math.max);

/// The largest magnitude of the items of a complex [matrix].
double _complexMaxAbs(ComplexMatrix matrix) =>
    matrix.flattenData.fold<double>(0, (m, value) => math.max(m, value.abs()));

/// The infinity norm (largest row sum of magnitudes) of a complex [matrix].
double _complexNormInf(ComplexMatrix matrix) => List.generate(
  matrix.rowCount,
  (i) => List.generate(
    matrix.columnCount,
    (j) => matrix(i, j).abs(),
  ).fold<double>(0, (sum, value) => sum + value),
).fold<double>(0, math.max);

/// The product of a real [matrix] and the vector [x].
List<double> _multiply(RealMatrix matrix, List<double> x) => List.generate(
  matrix.rowCount,
  (i) => List.generate(
    matrix.columnCount,
    (j) => matrix(i, j) * x[j],
  ).fold<double>(0, (sum, value) => sum + value),
);

/// The normwise backward error `||Ax - b|| / (||A|| * ||x||)` of the solution
/// [x] of the `Ax = b` system, in the infinity norm.
double _backwardError(RealMatrix matrix, List<double> x, List<double> b) {
  final ax = _multiply(matrix, x);
  final residual = List.generate(
    b.length,
    (i) => (ax[i] - b[i]).abs(),
  ).fold<double>(0, math.max);
  final normX = x.fold<double>(0, (m, value) => math.max(m, value.abs()));

  return residual / (_normInf(matrix) * normX);
}

/// The trace of a square matrix as a complex number.
Complex _trace(Matrix<dynamic> matrix) => List.generate(
  matrix.rowCount,
  (i) {
    final value = matrix(i, i);
    return value is Complex ? value : Complex.fromReal(value as double);
  },
).fold<Complex>(const Complex.zero(), (sum, value) => sum + value);

/// The sum of [values].
Complex _sum(List<Complex> values) =>
    values.fold<Complex>(const Complex.zero(), (sum, value) => sum + value);

/// Converts a real [matrix] into a complex matrix.
ComplexMatrix _toComplex(RealMatrix matrix) => ComplexMatrix.fromFlattenedData(
  rows: matrix.rowCount,
  columns: matrix.columnCount,
  data: matrix.flattenData.map(Complex.fromReal).toList(),
);

/// The exact determinants of some of the test matrices, with the largest
/// error that is accepted.
final _determinants = <String, (double, double)>{
  'Pascal (n = 4)': (1, 0),
  'Pascal (n = 8)': (1, 1.0e-10),
  'Pascal (n = 12)': (1, 1.0e-6),
  'MINIJ (n = 6)': (1, 1.0e-14),
  'Moler (n = 6)': (1, 1.0e-12),
  'Frank (n = 6)': (1, 1.0e-13),
  'Frank (n = 12)': (1, 1.0e-8),
  'Kahan (n = 10)': (math.pow(math.sin(1.2), 45).toDouble(), 1.0e-18),
  'Poisson (n = 10)': (11, 1.0e-13),
  'Clement (n = 6)': (-225, 1.0e-11),
  'Clement (n = 7)': (0, 1.0e-10),
  'Vandermonde (6x6)': (34560, 1.0e-9),
  'Orthogonal (n = 6)': (-1, 1.0e-14),
  'Rank 1 (n = 5)': (0, 1.0e-12),
  'Rank 2 (n = 6)': (0, 1.0e-12),
  'Jordan block (n = 3)': (8, 0),
};

/// The matrices on which the iterative solvers converge, starting from the
/// zero vector. The results agree with textbook implementations of the
/// methods. On the other matrices, the iterations diverge (or stall) and the
/// solvers throw.
const _jacobiConverges = {
  'Kahan (n = 10)',
  'Poisson (n = 10)',
  'Diagonally dominant (n = 8)',
  'Jordan block (n = 3)',
};

const _gaussSeidelConverges = {
  'Pascal (n = 4)',
  'Lehmer (n = 6)',
  'MINIJ (n = 6)',
  'Frank (n = 6)',
  'Kahan (n = 10)',
  'Poisson (n = 10)',
  'Diagonally dominant (n = 8)',
  'Rank 1 (n = 5)',
  'Jordan block (n = 3)',
};

const _sorConverges = {
  'Pascal (n = 4)',
  'Lehmer (n = 6)',
  'MINIJ (n = 6)',
  'Kahan (n = 10)',
  'Poisson (n = 10)',
  'Diagonally dominant (n = 8)',
  'Rank 1 (n = 5)',
  'Jordan block (n = 3)',
};

void main() {
  group('Real test matrices', () {
    for (final testMatrix in testMatrices) {
      final matrix = testMatrix.matrix;
      final n = matrix.rowCount;
      final singular = testMatrix.rank != n;

      group(testMatrix.name, () {
        test('Rank', () {
          expect(matrix.rank(), equals(testMatrix.rank));
        });

        test('QR decomposition', () {
          expectValidRealQR(matrix, matrix.qrDecomposition());
        });

        test('Singular value decomposition', () {
          expectValidRealSVD(matrix, matrix.singleValueDecomposition());
        });

        if (!matrix.isSquareMatrix) {
          test('Square matrix operations throw', () {
            expect(matrix.determinant, throwsA(isA<MatrixException>()));
            expect(matrix.inverse, throwsA(isA<MatrixException>()));
            expect(matrix.eigenvalues, throwsA(isA<MatrixException>()));
            expect(
              matrix.characteristicPolynomial,
              throwsA(isA<MatrixException>()),
            );
          });

          return;
        }

        test('LU decomposition', () {
          final [l, u, p] = matrix.luDecomposition();

          expectRealMatrixClose(l * u, p * matrix, tolerance: 1.0e-15);
        });

        test('Inverse', () {
          if (singular) {
            expect(matrix.inverse, throwsA(isA<MatrixException>()));
          } else {
            final inverse = matrix.inverse();
            final residual = _maxAbs(
              matrix * inverse -
                  RealMatrix(rows: n, columns: n, identity: true),
            );
            expect(
              residual / (_normInf(matrix) * _normInf(inverse)),
              lessThan(1.0e-15),
            );
          }
        });

        final determinant = _determinants[testMatrix.name];
        if (determinant != null) {
          test('Determinant', () {
            final (value, tolerance) = determinant;

            expect(
              (matrix.determinant() - value).abs(),
              lessThanOrEqualTo(tolerance),
            );
          });
        }

        test('Eigenvalues', () {
          final eigenvalues = matrix.eigenvalues();
          final scale = math.max(1, _maxAbs(matrix));

          final difference = _sum(eigenvalues) - _trace(matrix);
          expect(difference.abs(), lessThan(1.0e-13 * n * scale));
          expect(
            _sum(eigenvalues).imaginary.abs(),
            lessThan(1.0e-13 * n * scale),
          );

          final exact = testMatrix.eigenvalues;
          if (exact != null) {
            // The error is at most 6.1e-16 * ||A|| on these matrices
            expectSameEigenvalues(
              eigenvalues,
              exact,
              tolerance: 1.0e-14 * scale,
            );
          }
        });

        test('Characteristic polynomial', () {
          final coefficients = matrix.characteristicPolynomial().coefficients;
          final scale = math.max(1, _maxAbs(matrix));

          expect(coefficients.length, equals(n + 1));
          expect(coefficients.first, equals(const Complex.fromReal(1)));
          expect(
            (coefficients[1] + _trace(matrix)).abs(),
            lessThan(1.0e-13 * n * scale),
          );
        });

        test('Eigendecomposition', () {
          if (testMatrix == jordan) {
            expect(matrix.eigenDecomposition, throwsA(isA<MatrixException>()));
            return;
          }

          final [v, d, inverseV] = matrix.eigenDecomposition();
          final identity = RealMatrix(rows: n, columns: n, identity: true);

          expectRealMatrixClose(matrix * v, v * d, tolerance: 1.0e-13);
          expectRealMatrixClose(v * inverseV, identity, tolerance: 1.0e-8);
        });

        if (matrix.isSymmetric()) {
          test('Cholesky decomposition', () {
            if (testMatrix.spd) {
              final [l, lt] = matrix.choleskyDecomposition();
              expectRealMatrixClose(l * lt, matrix, tolerance: 1.0e-15);
            } else {
              expect(
                matrix.choleskyDecomposition,
                throwsA(isA<SystemSolverException>()),
              );
            }
          });
        }

        // The exact solution is x_i = 1 + i/n
        final x = List.generate(n, (i) => 1 + i / n);
        final b = _multiply(matrix, x);

        test('Direct solvers', () {
          final solvers = [
            GaussianElimination(matrix: matrix, knownValues: b),
            LUSolver(matrix: matrix, knownValues: b),
            if (testMatrix.spd) CholeskySolver(matrix: matrix, knownValues: b),
          ];

          for (final solver in solvers) {
            if (singular || testMatrix.name == 'Hilbert (n = 12)') {
              expect(solver.solve, throwsA(isA<SystemSolverException>()));
            } else {
              expect(
                _backwardError(matrix, solver.solve(), b),
                lessThan(1.0e-15),
                reason: '${solver.runtimeType}',
              );
            }
          }
        });

        test('Iterative solvers', () {
          final solvers = <(SystemSolver Function(), Set<String>)>[
            (
              () => JacobiSolver(matrix: matrix, knownValues: b),
              _jacobiConverges,
            ),
            (
              () => GaussSeidelSolver(matrix: matrix, knownValues: b),
              _gaussSeidelConverges,
            ),
            (
              () => SORSolver(matrix: matrix, knownValues: b, w: 1.5),
              _sorConverges,
            ),
          ];

          for (final (solver, converges) in solvers) {
            if (converges.contains(testMatrix.name)) {
              expect(
                _backwardError(matrix, solver().solve(), b),
                lessThan(1.0e-9),
                reason: '${solver().runtimeType}',
              );
            } else {
              expect(
                () => solver().solve(),
                throwsA(isA<SystemSolverException>()),
              );
            }
          }
        });
      });
    }
  });

  group('Complex test matrices', () {
    for (final testMatrix in complexTestMatrices) {
      final matrix = testMatrix.matrix;
      final n = matrix.rowCount;
      final identity = ComplexMatrix(rows: n, columns: n, identity: true);

      group(testMatrix.name, () {
        test('Rank', () {
          expect(matrix.rank(), equals(testMatrix.rank));
        });

        test('LU decomposition', () {
          final [l, u, p] = matrix.luDecomposition();

          expectComplexMatrixClose(l * u, p * matrix, tolerance: 1.0e-15);
        });

        test('QR decomposition', () {
          expectValidComplexQR(matrix, matrix.qrDecomposition());
        });

        test('Singular value decomposition', () {
          expectValidComplexSVD(matrix, matrix.singleValueDecomposition());
        });

        test('Inverse', () {
          if (testMatrix.rank != n) {
            expect(matrix.inverse, throwsA(isA<MatrixException>()));
          } else {
            final inverse = matrix.inverse();
            final residual = _complexMaxAbs(matrix * inverse - identity);

            // The residual relative to ||A|| * ||A^-1||
            expect(
              residual / (_complexNormInf(matrix) * _complexNormInf(inverse)),
              lessThan(1.0e-15),
            );
          }
        });

        test('Eigenvalues and characteristic polynomial', () {
          final trace = _trace(matrix);
          final coefficients = matrix.characteristicPolynomial().coefficients;

          expect((_sum(matrix.eigenvalues()) - trace).abs(), lessThan(1.0e-13));
          expect(coefficients.length, equals(n + 1));
          expect((coefficients[1] + trace).abs(), lessThan(1.0e-13));
        });

        test('Eigendecomposition', () {
          expectValidComplexEigendecomposition(
            matrix,
            matrix.eigenDecomposition(),
          );
        });

        if (testMatrix.hpd) {
          test('Cholesky decomposition', () {
            final [l, lh] = matrix.choleskyDecomposition();

            expectComplexMatrixClose(l * lh, matrix, tolerance: 1.0e-15);
          });

          test('The eigenvalues are real and positive', () {
            for (final eigenvalue in matrix.eigenvalues()) {
              expect(eigenvalue.imaginary.abs(), lessThan(1.0e-14));
              expect(eigenvalue.real, greaterThan(0));
            }
          });
        }
      });
    }

    for (final n in [4, 8]) {
      test('Fourier (n = $n) is unitary, with eigenvalues 1, -1, i, -i', () {
        final matrix = fourier(n).matrix;

        expectComplexMatrixClose(
          matrix.inverse(),
          conjugateTranspose(matrix),
          tolerance: 1.0e-15,
        );
        expect(matrix.determinant().abs(), closeTo(1, 1.0e-14));

        for (final eigenvalue in matrix.eigenvalues()) {
          expect(
            (eigenvalue.pow(4) - const Complex.fromReal(1)).abs(),
            lessThan(1.0e-14),
          );
        }
      });
    }

    test('The only non-zero eigenvalue of a rank 1 matrix is its trace', () {
      final matrix = complexRankOne(4).matrix;
      final eigenvalues = [...matrix.eigenvalues()]
        ..sort((a, b) => b.abs().compareTo(a.abs()));

      expect((eigenvalues.first - _trace(matrix)).abs(), lessThan(1.0e-13));
      for (final eigenvalue in eigenvalues.skip(1)) {
        expect(eigenvalue.abs(), lessThan(1.0e-13));
      }
    });
  });

  group('Regressions', () {
    // The exact characteristic polynomials of the Pascal matrices, computed
    // with rational arithmetic
    const pascal8 = <double>[
      1,
      -4707,
      744193,
      -9952274,
      21537270,
      -9952274,
      744193,
      -4707,
      1,
    ];
    // (the three middle coefficients, 13499435968309125 and 27414197906689626,
    // are rounded to the closest double)
    const pascal12 = <double>[
      1,
      -956385,
      18952951005,
      -17605464402686,
      1338642053600985,
      -13499435968309124,
      27414197906689624,
      -13499435968309124,
      1338642053600985,
      -17605464402686,
      18952951005,
      -956385,
      1,
    ];

    /// Expects the coefficients of [polynomial] to differ from [exact] at
    /// most by [tolerance], relative to the magnitude of each coefficient.
    void expectCoefficients(
      Algebraic polynomial,
      List<double> exact,
      double tolerance,
    ) {
      final coefficients = polynomial.coefficients;

      expect(coefficients.length, equals(exact.length));
      for (var i = 0; i < coefficients.length; i++) {
        final value = exact[i];
        expect(
          (coefficients[i] - Complex.fromReal(value)).abs(),
          lessThanOrEqualTo(tolerance * value.abs()),
          reason: 'Coefficient $i',
        );
      }
    }

    // The error is at most 1.1e-10 (on the constant term)
    test('Characteristic polynomial of Pascal (n = 8)', () {
      expectCoefficients(
        pascal(8).matrix.characteristicPolynomial(),
        pascal8,
        1.0e-9,
      );
    });

    test(
      'Characteristic polynomial of Pascal (n = 8), as a complex matrix',
      () {
        expectCoefficients(
          _toComplex(pascal(8).matrix).characteristicPolynomial(),
          pascal8,
          1.0e-9,
        );
      },
    );

    test('Characteristic polynomial of Pascal (n = 12)', () {
      expectCoefficients(
        pascal(12).matrix.characteristicPolynomial(),
        pascal12,
        1.0e-5,
      );
      expectCoefficients(
        _toComplex(pascal(12).matrix).characteristicPolynomial(),
        pascal12,
        1.0e-5,
      );
    });

    test('Eigenvalues of a real Jordan block', () {
      expectSameEigenvalues(jordan.matrix.eigenvalues(), jordan.eigenvalues!);
    });

    test('Eigenvalues of a complex Jordan block', () {
      const eigenvalue = Complex(1, 2);
      final matrix = ComplexMatrix.fromData(
        rows: 3,
        columns: 3,
        data: const [
          [eigenvalue, Complex.fromReal(1), Complex.zero()],
          [Complex.zero(), eigenvalue, Complex.fromReal(1)],
          [Complex.zero(), Complex.zero(), eigenvalue],
        ],
      );

      expectSameEigenvalues(
        matrix.eigenvalues(),
        List.filled(3, eigenvalue),
      );
      expect(matrix.eigenDecomposition, throwsA(isA<MatrixException>()));
    });
  });
}
