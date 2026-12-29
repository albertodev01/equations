import 'dart:math';

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../real/solver_checks.dart';

/// Builds a [ComplexSystemSolver] for the `Ax = b` system, where `A` is
/// [matrix] and `b` is [knownValues].
typedef ComplexSolverFactory = ComplexSystemSolver Function(
  ComplexMatrix matrix,
  List<Complex> knownValues, {
  double precision,
});

/// The complex direct solvers that work with any non-singular matrix. The keys
/// are the same as [generalDirectSolvers].
final complexGeneralDirectSolvers = <String, ComplexSolverFactory>{
  'GaussianElimination': (matrix, knownValues, {precision = 1.0e-10}) =>
      ComplexGaussianElimination(
        matrix: matrix,
        knownValues: knownValues,
        precision: precision,
      ),
  'LUSolver': (matrix, knownValues, {precision = 1.0e-10}) => ComplexLUSolver(
    matrix: matrix,
    knownValues: knownValues,
    precision: precision,
  ),
};

/// The complex iterative solvers, with their default settings. The keys are the
/// same as [iterativeSolvers].
final complexIterativeSolvers = <String, ComplexSolverFactory>{
  'JacobiSolver': (matrix, knownValues, {precision = 1.0e-10}) =>
      ComplexJacobiSolver(
        matrix: matrix,
        knownValues: knownValues,
        precision: precision,
      ),
  'GaussSeidelSolver': (matrix, knownValues, {precision = 1.0e-10}) =>
      ComplexGaussSeidelSolver(
        matrix: matrix,
        knownValues: knownValues,
        precision: precision,
      ),
  'SORSolver (w = 1.2)': (matrix, knownValues, {precision = 1.0e-10}) =>
      ComplexSORSolver(
        matrix: matrix,
        knownValues: knownValues,
        w: 1.2,
        precision: precision,
      ),
};

/// Every complex solver. The keys are the same as [allSolvers]. All of them can
/// solve Hermitian positive-definite, strictly diagonally dominant systems.
final allComplexSolvers = <String, ComplexSolverFactory>{
  ...complexGeneralDirectSolvers,
  'CholeskySolver': (matrix, knownValues, {precision = 1.0e-10}) =>
      ComplexCholeskySolver(
        matrix: matrix,
        knownValues: knownValues,
        precision: precision,
      ),
  ...complexIterativeSolvers,
};

/// Shorthand for a [Complex] number.
Complex c(double real, [double imaginary = 0]) => Complex(real, imaginary);

/// Builds a [ComplexMatrix] from a list of rows.
ComplexMatrix complexMatrixOf(List<List<Complex>> rows) =>
    ComplexMatrix.fromData(
      rows: rows.length,
      columns: rows.first.length,
      data: rows,
    );

/// The same values of [matrix], as complex numbers.
ComplexMatrix toComplexMatrix(RealMatrix matrix) =>
    ComplexMatrix.fromFlattenedData(
      rows: matrix.rowCount,
      columns: matrix.columnCount,
      data: toComplex(matrix.flattenData),
    );

/// The same values of [values], as complex numbers.
List<Complex> toComplex(List<double> values) =>
    values.map(Complex.fromReal).toList();

/// A random `n x n` matrix whose elements have both parts in `[-1, 1]`.
ComplexMatrix randomComplexMatrix(int n, Random random) =>
    ComplexMatrix.fromFlattenedData(
      rows: n,
      columns: n,
      data: List<Complex>.generate(
        n * n,
        (_) => Complex(
          2 * random.nextDouble() - 1,
          2 * random.nextDouble() - 1,
        ),
      ),
    );

/// Replaces the diagonal of [matrix] so that it becomes strictly diagonally
/// dominant. The phase of the elements on the diagonal is given by [phase].
ComplexMatrix withDominantDiagonal(
  ComplexMatrix matrix,
  Random random, {
  double Function()? phase,
}) {
  final n = matrix.rowCount;

  return ComplexMatrix.fromFlattenedData(
    rows: n,
    columns: n,
    data: List<Complex>.generate(n * n, (k) {
      final i = k ~/ n;
      if (i != k % n) {
        return matrix(i, k % n);
      }

      var modulus = 1 + random.nextDouble();
      for (var j = 0; j < n; ++j) {
        modulus += j == i ? 0 : matrix(i, j).abs();
      }

      final angle = phase?.call() ?? 0;
      return Complex(modulus * cos(angle), modulus * sin(angle));
    }),
  );
}

/// A random `n x n` Hermitian, strictly diagonally dominant matrix with a
/// positive diagonal. Such a matrix is also positive-definite.
ComplexMatrix randomDominantHpdMatrix(int n, Random random) {
  final matrix = randomComplexMatrix(n, random);

  return withDominantDiagonal(matrix + matrix.conjugateTranspose(), random);
}

/// A random `n x n` Hermitian positive-definite matrix that is usually not
/// diagonally dominant: `B^H B + 0.1 I`, where `B` is random. The upper
/// triangle is copied from the lower one, so that the matrix is exactly
/// Hermitian.
ComplexMatrix randomHpdMatrix(int n, Random random) {
  final b = randomComplexMatrix(n, random);
  final product = b.conjugateTranspose() * b;

  return ComplexMatrix.fromFlattenedData(
    rows: n,
    columns: n,
    data: List<Complex>.generate(n * n, (k) {
      final i = k ~/ n;
      final j = k % n;
      if (i == j) {
        return Complex.fromReal(product(i, i).real + 0.1);
      }

      return i > j ? product(i, j) : product(j, i).conjugate();
    }),
  );
}

/// Multiplies each element `(i, j)` of [matrix] by `phases[i]` and by the
/// conjugate of `phases[j]`, where the [phases] have a modulus of 1.
///
/// This is the similarity `D A D^-1`, where `D` is the unitary diagonal matrix
/// of the [phases]. The eigenvalues, the condition number and the convergence
/// of the iterative methods are the same as [matrix], but the elements are
/// complex. If `Ax = b`, the new system has solution `Dx` and known values
/// `Db`.
ComplexMatrix withPhases(RealMatrix matrix, List<Complex> phases) {
  final n = matrix.rowCount;

  return ComplexMatrix.fromFlattenedData(
    rows: n,
    columns: n,
    data: List<Complex>.generate(n * n, (k) {
      final i = k ~/ n;
      final j = k % n;

      return Complex.fromReal(matrix(i, j)) * phases[i] * phases[j].conjugate();
    }),
  );
}

/// The first [n] powers of `i`. Products with these numbers are exact.
List<Complex> powersOfI(int n) =>
    List<Complex>.generate(n, (k) => [c(1), c(0, 1), c(-1), c(0, -1)][k % 4]);

/// The `n x n` matrix of the discrete Fourier transform. Its inverse is the
/// conjugate transpose divided by [n].
ComplexMatrix fourierMatrix(int n) => ComplexMatrix.fromFlattenedData(
  rows: n,
  columns: n,
  data: List<Complex>.generate(n * n, (k) {
    final angle = -2 * pi * ((k ~/ n) * (k % n) % n) / n;
    return Complex(cos(angle), sin(angle));
  }),
);

/// Multiplies every element of [matrix] by [factor].
ComplexMatrix scaleComplex(ComplexMatrix matrix, Complex factor) =>
    ComplexMatrix.fromFlattenedData(
      rows: matrix.rowCount,
      columns: matrix.columnCount,
      data: matrix.flattenData.map((value) => value * factor).toList(),
    );

/// A random vector of length [n] whose elements have both parts in `[-10, 10]`.
List<Complex> randomComplexVector(int n, Random random) =>
    List<Complex>.generate(
      n,
      (_) => Complex(
        20 * random.nextDouble() - 10,
        20 * random.nextDouble() - 10,
      ),
    );

/// Computes the product `Ax`, where `A` is [matrix].
List<Complex> multiplyComplex(ComplexMatrix matrix, List<Complex> x) =>
    List<Complex>.generate(
      matrix.rowCount,
      (i) => Iterable<int>.generate(matrix.columnCount).fold<Complex>(
        const Complex.zero(),
        (sum, j) => sum + matrix(i, j) * x[j],
      ),
    );

/// Solves `Ax = b` without any complex number. If `A = P + iQ`, the system is
/// equivalent to a real one of size `2n`:
///
/// ```txt
/// [P, -Q] [Re(x)] = [Re(b)]
/// [Q,  P] [Im(x)] = [Im(b)]
/// ```
List<Complex> solveAsRealSystem(ComplexMatrix matrix, List<Complex> b) {
  final n = matrix.rowCount;
  final solution = LUSolver(
    matrix: RealMatrix.fromFlattenedData(
      rows: 2 * n,
      columns: 2 * n,
      data: List<double>.generate(4 * n * n, (k) {
        final row = k ~/ (2 * n);
        final column = k % (2 * n);
        final value = matrix(row % n, column % n);

        if ((row < n) == (column < n)) {
          return value.real;
        }
        return row < n ? -value.imaginary : value.imaginary;
      }),
    ),
    knownValues: [
      ...b.map((value) => value.real),
      ...b.map((value) => value.imaginary),
    ],
  ).solve();

  return List<Complex>.generate(n, (i) => c(solution[i], solution[n + i]));
}

/// Expects [actual] and [expected] to have the same length and elements whose
/// difference has a modulus of at most [tolerance] times
/// `max(1, largest |expected|)`.
void expectComplexVectorClose(
  List<Complex> actual,
  List<Complex> expected, {
  double tolerance = 1.0e-8,
}) {
  expect(actual, hasLength(expected.length));

  final limit = tolerance * max(1, maxAbs(expected.map((v) => v.abs())));
  for (var i = 0; i < expected.length; ++i) {
    expect(
      (actual[i] - expected[i]).abs(),
      lessThanOrEqualTo(limit),
      reason: 'Element $i: expected ${expected[i]}, got ${actual[i]}',
    );
  }
}

/// The complex version of [expectSmallResidual].
void expectSmallComplexResidual(
  ComplexSystemSolver solver,
  List<Complex> solution, {
  double tolerance = 1.0e-12,
}) {
  final scale =
      solver.size *
      maxAbs(solver.matrix.flattenData.map((v) => v.abs())) *
      max(1, maxAbs(solution.map((v) => v.abs())));

  expect(
    solver.computeResidualNorm(solution),
    lessThanOrEqualTo(tolerance * scale),
  );
}
