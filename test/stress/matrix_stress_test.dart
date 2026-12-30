import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

RealMatrix _identity(int n) => RealMatrix(rows: n, columns: n, identity: true);

ComplexMatrix _complexIdentity(int n) =>
    ComplexMatrix(rows: n, columns: n, identity: true);

/// Verifies all the decompositions and the eigenvalues of a real matrix.
void _verifyReal(RealMatrix matrix) {
  final size = largest(matrix.flattenData);
  final scale = size == 0 ? 1.0 : size;
  final reason = '$matrix';

  void isClose(RealMatrix actual, RealMatrix expected, [double error = 1e-12]) {
    final difference = (actual - expected).flattenData;
    expect(
      largest(difference.map((value) => value / scale)),
      lessThan(error),
      reason: reason,
    );
  }

  void isOrthogonal(RealMatrix q) => expect(
    largest((q.transpose() * q - _identity(q.columnCount)).flattenData),
    lessThan(1e-12),
    reason: reason,
  );

  final [q, r] = matrix.qrDecomposition();
  isClose(q * r, matrix);
  isOrthogonal(q);

  final [e, u, v] = matrix.singleValueDecomposition();
  isClose(u * e * v.transpose(), matrix);
  isOrthogonal(u);
  isOrthogonal(v);
  for (var i = 1; i < math.min(e.rowCount, e.columnCount); ++i) {
    expect(e(i, i), inInclusiveRange(0, e(i - 1, i - 1)), reason: reason);
  }

  if (!matrix.isSquareMatrix) {
    return;
  }

  final [lower, upper, permutation] = matrix.luDecomposition();
  isClose(lower * upper, permutation * matrix);

  final sum = matrix.eigenvalues().fold<Complex>(
    const Complex.zero(),
    (sum, value) => sum + value,
  );
  expect(
    (sum - Complex.fromReal(matrix.trace())).abs() / scale,
    lessThan(1e-10),
    reason: reason,
  );

  try {
    final [v, d, inverse] = matrix.eigenDecomposition();
    isClose(v * d * inverse, matrix, matrix.isSymmetric() ? 1e-12 : 1e-6);
  } on MatrixException {
    // Not all matrices are diagonalizable, but the symmetric ones always are
    expect(matrix.isSymmetric(), isFalse, reason: reason);
  }
}

/// Verifies all the decompositions and the eigenvalues of a complex matrix.
void _verifyComplex(ComplexMatrix matrix) {
  final size = largestModulus(matrix.flattenData);
  final scale = size == 0 ? 1.0 : size;
  final reason = '$matrix';

  void isClose(
    ComplexMatrix actual,
    ComplexMatrix expected, [
    double error = 1e-12,
  ]) => expect(
    largestModulus((actual - expected).flattenData) / scale,
    lessThan(error),
    reason: reason,
  );

  void isUnitary(ComplexMatrix q) => expect(
    largestModulus(
      (q.conjugateTranspose() * q - _complexIdentity(q.columnCount))
          .flattenData,
    ),
    lessThan(1e-12),
    reason: reason,
  );

  final [q, r] = matrix.qrDecomposition();
  isClose(q * r, matrix);
  isUnitary(q);

  final [e, u, v] = matrix.singleValueDecomposition();
  isClose(u * e * v.conjugateTranspose(), matrix);
  isUnitary(u);
  isUnitary(v);

  if (!matrix.isSquareMatrix) {
    return;
  }

  final [lower, upper, permutation] = matrix.luDecomposition();
  isClose(lower * upper, permutation * matrix);

  final sum = matrix.eigenvalues().fold<Complex>(
    const Complex.zero(),
    (sum, value) => sum + value,
  );
  expect((sum - matrix.trace()).abs() / scale, lessThan(1e-10), reason: reason);

  try {
    final [v, d, inverse] = matrix.eigenDecomposition();
    isClose(v * d * inverse, matrix, 1e-6);
  } on MatrixException {
    expect(matrix.isHermitian(), isFalse, reason: reason);
  }
}

void main() {
  test('Determinant, rank and inverse agree with exact arithmetic', () {
    final generator = Generator(1);
    for (var i = 0; i < 2000; ++i) {
      final n = generator.integer(1, 7);
      // Small ranges give many singular matrices
      final range = generator.boolean() ? 2 : 9;
      final items = generator.table(
        n,
        n,
        () => generator.integer(-range, range),
      );
      final matrix = realMatrix(
        items
            .map((row) => row.map((value) => value.toDouble()).toList())
            .toList(),
      );
      final determinant = exactDeterminant(items).toDouble();

      expect(
        (matrix.determinant() - determinant).abs() /
            math.max(1, determinant.abs()),
        lessThan(1e-10),
        reason: '$matrix',
      );

      // The rank and the inverse of larger singular matrices can be wrong: see
      // 'known_bugs_test.dart'
      if (determinant == 0 && n > 4) {
        continue;
      }

      expect(matrix.rank(), equals(exactRank(items)), reason: '$matrix');

      if (determinant == 0) {
        expect(
          matrix.inverse,
          throwsA(isA<MatrixException>()),
          reason: '$matrix',
        );
      } else {
        expect(
          largest((matrix * matrix.inverse() - _identity(n)).flattenData),
          lessThan(1e-10),
          reason: '$matrix',
        );
      }
    }
  });

  test('Rank of rectangular matrices', () {
    final generator = Generator(2);
    for (var i = 0; i < 2000; ++i) {
      final items = generator.table(
        generator.integer(1, 4),
        generator.integer(1, 4),
        () => generator.integer(-1, 1),
      );
      final matrix = realMatrix(
        items
            .map((row) => row.map((value) => value.toDouble()).toList())
            .toList(),
      );
      expect(matrix.rank(), equals(exactRank(items)), reason: '$matrix');
    }
  });

  group('Decompositions of real matrices', () {
    test('Random rectangular matrices', () {
      final generator = Generator(3);
      for (var i = 0; i < 800; ++i) {
        _verifyReal(
          realMatrix(
            generator.table(
              generator.integer(1, 7),
              generator.integer(1, 7),
              () => generator.uniform(-1, 1),
            ),
          ),
        );
      }
    });

    // Sparse matrices with a few distinct values have repeated and defective
    // eigenvalues, and they are known to cause endless loops in QR algorithms.
    test('Sparse matrices with 0 and 1', () {
      final generator = Generator(4);
      for (var i = 0; i < 4000; ++i) {
        final n = generator.integer(2, 8);
        _verifyReal(
          realMatrix(
            generator.table(n, n, () => generator.integer(0, 2) == 0 ? 1 : 0),
          ),
        );
      }
    });

    test('Permutation matrices', () {
      final generator = Generator(5);
      for (var i = 0; i < 500; ++i) {
        final n = generator.integer(3, 9);
        final order = List<int>.generate(n, (j) => j);
        for (var j = n - 1; j > 0; --j) {
          final k = generator.integer(0, j);
          final item = order[j];
          order[j] = order[k];
          order[k] = item;
        }
        _verifyReal(
          realMatrix(
            List<List<double>>.generate(
              n,
              (r) => List<double>.generate(n, (c) => order[r] == c ? 1 : 0),
            ),
          ),
        );
      }
    });

    test('Items with different magnitudes, also symmetric', () {
      final generator = Generator(6);
      for (var i = 0; i < 800; ++i) {
        // The 2x2 symmetric case is in 'known_bugs_test.dart'
        final n = generator.integer(3, 7);
        final items = generator.table(n, n, () => generator.anyMagnitude(8));
        _verifyReal(realMatrix(items));

        for (var r = 0; r < n; ++r) {
          for (var c = 0; c < r; ++c) {
            items[r][c] = items[c][r];
          }
        }
        _verifyReal(realMatrix(items));
      }
    });

    test('Huge and tiny items', () {
      final generator = Generator(7);
      for (final scale in [1e-200, 1e-100, 1e100, 1e200]) {
        for (var i = 0; i < 100; ++i) {
          final n = generator.integer(2, 5);
          _verifyReal(
            realMatrix(
              generator.table(n, n, () => generator.uniform(-1, 1) * scale),
            ),
          );
        }
      }
    });
  });

  group('Decompositions of complex matrices', () {
    test('Random rectangular matrices', () {
      final generator = Generator(8);
      for (var i = 0; i < 600; ++i) {
        _verifyComplex(
          complexMatrix(
            generator.table(
              generator.integer(1, 6),
              generator.integer(1, 6),
              () => generator.complex(1),
            ),
          ),
        );
      }
    });

    test('Gaussian integers, also Hermitian', () {
      final generator = Generator(9);
      for (var i = 0; i < 800; ++i) {
        final n = generator.integer(1, 6);
        final items = generator.table(
          n,
          n,
          () => Complex(
            generator.integer(-1, 1).toDouble(),
            generator.integer(-1, 1).toDouble(),
          ),
        );
        _verifyComplex(complexMatrix(items));

        for (var r = 0; r < n; ++r) {
          items[r][r] = Complex.fromReal(items[r][r].real);
          for (var c = 0; c < r; ++c) {
            items[r][c] = items[c][r].conjugate();
          }
        }
        _verifyComplex(complexMatrix(items));
      }
    });
  });
}
