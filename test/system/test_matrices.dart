import 'dart:math' as math;

import 'package:equations/equations.dart';

/// A real test matrix class. The known properties come from the definitions,
/// not from a computation:
///
///  - [spd] is `true` when the matrix is symmetric positive definite;
///  - [diagonallyDominant] is `true` when the matrix is strictly diagonally
///    dominant by rows (so the Jacobi and Gauss-Seidel methods converge);
///  - [rank] and [eigenvalues] are given when they are known exactly.
final class TestMatrix {
  /// Creates a test matrix.
  const new({
    required this.name,
    required this.matrix,
    this.spd = false,
    this.diagonallyDominant = false,
    this.rank,
    this.eigenvalues,
  });

  /// The name of the matrix (and its parameters).
  final String name;

  /// The matrix.
  final RealMatrix matrix;

  /// Whether the matrix is symmetric positive definite.
  final bool spd;

  /// Whether the matrix is strictly diagonally dominant by rows.
  final bool diagonallyDominant;

  /// The exact rank, when it's known.
  final int? rank;

  /// The exact eigenvalues, when they are known (in any order).
  final List<Complex>? eigenvalues;

  @override
  String toString() => name;
}

/// A complex test matrix. See [TestMatrix].
final class ComplexTestMatrix {
  /// Creates a complex test matrix.
  const new({
    required this.name,
    required this.matrix,
    this.hpd = false,
    this.rank,
    this.eigenvalues,
  });

  /// The name of the matrix (and its parameters).
  final String name;

  /// The matrix.
  final ComplexMatrix matrix;

  /// Whether the matrix is Hermitian positive definite.
  final bool hpd;

  /// The exact rank, when it's known.
  final int? rank;

  /// The exact eigenvalues, when they are known (in any order).
  final List<Complex>? eigenvalues;

  @override
  String toString() => name;
}

/// Builds a [rows] x [columns] real matrix whose item `(i, j)` is
/// `entry(i, j)`, with indices starting from 1 as in the definitions.
RealMatrix _real(int rows, int columns, double Function(int i, int j) entry) =>
    RealMatrix.fromFlattenedData(
      rows: rows,
      columns: columns,
      data: List.generate(
        rows * columns,
        (k) => entry(k ~/ columns + 1, k % columns + 1),
      ),
    );

/// Builds a complex matrix like [_real].
ComplexMatrix _complex(
  int rows,
  int columns,
  Complex Function(int i, int j) entry,
) => ComplexMatrix.fromFlattenedData(
  rows: rows,
  columns: columns,
  data: List.generate(
    rows * columns,
    (k) => entry(k ~/ columns + 1, k % columns + 1),
  ),
);

/// The binomial coefficient `n choose k`.
double _binomial(int n, int k) => List.generate(
  k,
  (i) => (n - i) / (i + 1),
).fold<double>(1, (product, value) => product * value);

/// Real eigenvalues as [Complex] numbers.
List<Complex> _realValues(Iterable<double> values) =>
    values.map(Complex.fromReal).toList();

/// Hilbert matrix: `1/(i + j - 1)`. Symmetric positive definite and very
/// ill-conditioned (the condition number grows like `e^(3.5n)`).
TestMatrix hilbert(int n) => TestMatrix(
  name: 'Hilbert (n = $n)',
  matrix: _real(n, n, (i, j) => 1 / (i + j - 1)),
  spd: true,
  rank: n,
);

/// Pascal matrix: `binomial(i + j - 2, j - 1)`. Symmetric positive definite,
/// with integer entries and determinant 1.
TestMatrix pascal(int n) => TestMatrix(
  name: 'Pascal (n = $n)',
  matrix: _real(n, n, (i, j) => _binomial(i + j - 2, j - 1)),
  spd: true,
  rank: n,
);

/// Lehmer matrix: `min(i, j)/max(i, j)`. Symmetric positive definite.
TestMatrix lehmer(int n) => TestMatrix(
  name: 'Lehmer (n = $n)',
  matrix: _real(n, n, (i, j) => math.min(i, j) / math.max(i, j)),
  spd: true,
  rank: n,
);

/// MINIJ matrix: `min(i, j)`. Symmetric positive definite, with eigenvalues
/// `1/(2*(1 - cos((2k - 1)*pi/(2n + 1))))`.
TestMatrix minij(int n) => TestMatrix(
  name: 'MINIJ (n = $n)',
  matrix: _real(n, n, (i, j) => math.min(i, j).toDouble()),
  spd: true,
  rank: n,
  eigenvalues: _realValues(
    List.generate(
      n,
      (k) => 1 / (2 * (1 - math.cos((2 * k + 1) * math.pi / (2 * n + 1)))),
    ),
  ),
);

/// Moler matrix: `min(i, j) - 2` off the diagonal and `i` on the diagonal.
/// Symmetric positive definite, with one small eigenvalue.
TestMatrix moler(int n) => TestMatrix(
  name: 'Moler (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => i == j ? i.toDouble() : math.min(i, j) - 2.0,
  ),
  spd: true,
  rank: n,
);

/// Frank matrix: upper Hessenberg, with `n + 1 - max(i, j)` for `j >= i - 1`.
/// Its determinant is 1, and its small eigenvalues are ill-conditioned.
TestMatrix frank(int n) => TestMatrix(
  name: 'Frank (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => j >= i - 1 ? (n + 1 - math.max(i, j)).toDouble() : 0,
  ),
  rank: n,
);

/// Kahan matrix: upper triangular, `s^(i-1)` on the diagonal and
/// `-c*s^(i-1)` above it, with `s = sin(1.2)` and `c = cos(1.2)`. Gaussian
/// elimination doesn't reveal that it's almost singular.
TestMatrix kahan(int n) {
  final s = math.sin(1.2);
  final c = math.cos(1.2);

  return TestMatrix(
    name: 'Kahan (n = $n)',
    matrix: _real(n, n, (i, j) {
      final scale = math.pow(s, i - 1).toDouble();
      return i == j
          ? scale
          : j > i
          ? -c * scale
          : 0;
    }),
    rank: n,
  );
}

/// Wilkinson matrix W+: symmetric tridiagonal, `|i - (n + 1)/2|` on the
/// diagonal and 1 next to it. It has pairs of very close eigenvalues.
TestMatrix wilkinson(int n) => TestMatrix(
  name: 'Wilkinson (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => i == j
        ? (i - (n + 1) / 2).abs()
        : (i - j).abs() == 1
        ? 1
        : 0,
  ),
  rank: n,
);

/// The tridiagonal matrix of the discrete 1D Poisson equation: 2 on the
/// diagonal, -1 next to it. Symmetric positive definite, with eigenvalues
/// `2 - 2*cos(k*pi/(n + 1))`. It's only weakly diagonally dominant.
TestMatrix poisson(int n) => TestMatrix(
  name: 'Poisson (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => i == j
        ? 2
        : (i - j).abs() == 1
        ? -1
        : 0,
  ),
  spd: true,
  rank: n,
  eigenvalues: _realValues(
    List.generate(n, (k) => 2 - 2 * math.cos((k + 1) * math.pi / (n + 1))),
  ),
);

/// Clement matrix: tridiagonal with `i` above the diagonal and `n - i` below
/// it (zero diagonal). Its eigenvalues are `+/-(n - 1)`, `+/-(n - 3)`, ...
TestMatrix clement(int n) => TestMatrix(
  name: 'Clement (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => j == i + 1
        ? i.toDouble()
        : i == j + 1
        ? (n - j).toDouble()
        : 0,
  ),
  rank: n.isEven ? n : n - 1,
  eigenvalues: _realValues(List.generate(n, (k) => n - 1 - 2.0 * k)),
);

/// A non-symmetric, strictly diagonally dominant matrix: `1/(i + 2j)` off the
/// diagonal, and the diagonal is the sum of the other items of the row plus
/// `i`.
TestMatrix diagonallyDominant(int n) => TestMatrix(
  name: 'Diagonally dominant (n = $n)',
  matrix: _real(n, n, (i, j) {
    if (i != j) {
      return 1 / (i + 2 * j);
    }

    return List.generate(n, (k) => k + 1)
            .where((k) => k != i)
            .fold<double>(0, (sum, k) => sum + 1 / (i + 2 * k)) +
        i;
  }),
  diagonallyDominant: true,
  rank: n,
);

/// Vandermonde matrix of the points `1, 2, ..., n`: `i^(j - 1)`. Its
/// determinant is the product of `(j - i)` for `i < j`.
TestMatrix vandermonde(int rows, int columns) => TestMatrix(
  name: 'Vandermonde (${rows}x$columns)',
  matrix: _real(rows, columns, (i, j) => math.pow(i, j - 1).toDouble()),
  rank: math.min(rows, columns),
);

/// Symmetric orthogonal matrix `sqrt(2/(n + 1))*sin(i*j*pi/(n + 1))`. Its
/// eigenvalues are 1 and -1, and its condition number is 1.
TestMatrix orthogonal(int n) => TestMatrix(
  name: 'Orthogonal (n = $n)',
  matrix: _real(
    n,
    n,
    (i, j) => math.sqrt(2 / (n + 1)) * math.sin(i * j * math.pi / (n + 1)),
  ),
  rank: n,
  eigenvalues: _realValues([
    ...List<double>.filled((n + 1) ~/ 2, 1),
    ...List<double>.filled(n ~/ 2, -1),
  ]),
);

/// Circulant matrix whose first row is `1, 2, ..., n`. Its eigenvalues are
/// `sum c_j * w^(j*k)` with `w = e^(2*pi*i/n)`, so most of them are complex.
TestMatrix circulant(int n) => TestMatrix(
  name: 'Circulant (n = $n)',
  matrix: _real(n, n, (i, j) => ((j - i) % n + 1).toDouble()),
  rank: n,
  eigenvalues: List.generate(n, (k) {
    var real = 0.0;
    var imaginary = 0.0;
    for (var j = 0; j < n; j++) {
      final angle = 2 * math.pi * j * k / n;
      real += (j + 1) * math.cos(angle);
      imaginary += (j + 1) * math.sin(angle);
    }
    return Complex(real, imaginary);
  }),
);

/// The rank 1 matrix `i*j`.
TestMatrix rankOne(int n) => TestMatrix(
  name: 'Rank 1 (n = $n)',
  matrix: _real(n, n, (i, j) => (i * j).toDouble()),
  rank: 1,
);

/// The rank 2 matrix `i + j`.
TestMatrix rankTwo(int n) => TestMatrix(
  name: 'Rank 2 (n = $n)',
  matrix: _real(n, n, (i, j) => (i + j).toDouble()),
  rank: 2,
);

/// A defective matrix (a Jordan block), which is not diagonalizable.
final jordan = TestMatrix(
  name: 'Jordan block (n = 3)',
  matrix: _real(
    3,
    3,
    (i, j) => i == j
        ? 2
        : j == i + 1
        ? 1
        : 0,
  ),
  rank: 3,
  eigenvalues: _realValues([2, 2, 2]),
);

/// All the real test matrices.
final List<TestMatrix> testMatrices = [
  hilbert(4),
  hilbert(8),
  hilbert(12),
  pascal(4),
  pascal(8),
  pascal(12),
  lehmer(6),
  minij(6),
  moler(6),
  frank(6),
  frank(12),
  kahan(10),
  wilkinson(21),
  poisson(10),
  clement(6),
  clement(7),
  diagonallyDominant(8),
  vandermonde(6, 6),
  vandermonde(8, 4),
  vandermonde(3, 7),
  orthogonal(6),
  circulant(5),
  rankOne(5),
  rankTwo(6),
  jordan,
];

/// Fourier matrix: `w^((i - 1)*(j - 1))/sqrt(n)` with `w = e^(-2*pi*i/n)`. It's
/// unitary, and its eigenvalues are 1, -1, i and -i.
ComplexTestMatrix fourier(int n) => ComplexTestMatrix(
  name: 'Fourier (n = $n)',
  matrix: _complex(n, n, (i, j) {
    final angle = -2 * math.pi * (i - 1) * (j - 1) / n;
    final scale = 1 / math.sqrt(n);
    return Complex(scale * math.cos(angle), scale * math.sin(angle));
  }),
  rank: n,
);

/// A Hermitian positive definite matrix: `1/(i + j - 1) + i*(i - j)/(i + j)`
/// off the diagonal and `1/(2i - 1) + n` on it.
ComplexTestMatrix hermitian(int n) => ComplexTestMatrix(
  name: 'Hermitian (n = $n)',
  matrix: _complex(
    n,
    n,
    (i, j) => i == j
        ? Complex.fromReal(1 / (2 * i - 1) + n)
        : Complex(1 / (i + j - 1), (i - j) / (i + j)),
  ),
  hpd: true,
  rank: n,
);

/// A general complex matrix: `(i + j*i)/(i + j + 1)` (the second `i` is the
/// imaginary unit).
ComplexTestMatrix generalComplex(int n) => ComplexTestMatrix(
  name: 'General complex (n = $n)',
  matrix: _complex(n, n, (i, j) => Complex(i / (i + j + 1), j / (i + j + 1))),
  rank: n,
);

/// The rank 1 complex matrix `u * v^T` with `u_i = i + 1i` and
/// `v_j = j - 2i`.
ComplexTestMatrix complexRankOne(int n) => ComplexTestMatrix(
  name: 'Complex rank 1 (n = $n)',
  matrix: _complex(
    n,
    n,
    (i, j) => Complex(i.toDouble(), 1) * Complex(j.toDouble(), -2),
  ),
  rank: 1,
);

/// All the complex test matrices.
final List<ComplexTestMatrix> complexTestMatrices = [
  fourier(4),
  fourier(8),
  hermitian(5),
  generalComplex(6),
  complexRankOne(4),
];
