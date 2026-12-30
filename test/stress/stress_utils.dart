import 'dart:math' as math;

import 'package:equations/equations.dart';

/// Random generators with a fixed seed, so that the tests are reproducible.
final class Generator {
  /// Creates a generator from the given [seed].
  new(int seed) : _random = math.Random(seed);

  final math.Random _random;

  /// A random integer between [min] and [max], both included.
  int integer(int min, int max) => min + _random.nextInt(max - min + 1);

  /// A random boolean.
  bool boolean() => _random.nextBool();

  /// A random number between [min] and [max].
  double uniform(double min, double max) =>
      min + (max - min) * _random.nextDouble();

  /// A random number whose absolute value is between `10^-digits` and
  /// `10^digits`, where all the orders of magnitude are equally likely.
  double anyMagnitude(double digits) {
    final value = math.pow(10, uniform(-digits, digits)).toDouble();
    return boolean() ? value : -value;
  }

  /// A random complex number inside the square with the given half [side].
  Complex complex(double side) =>
      Complex(uniform(-side, side), uniform(-side, side));

  /// A square or rectangular table with random items.
  List<List<T>> table<T>(int rows, int columns, T Function() item) =>
      List<List<T>>.generate(
        rows,
        (_) => List<T>.generate(columns, (_) => item()),
      );
}

/// Builds a real matrix from its rows.
RealMatrix realMatrix(List<List<double>> rows) => RealMatrix.fromData(
  rows: rows.length,
  columns: rows.first.length,
  data: rows,
);

/// Builds a complex matrix from its rows.
ComplexMatrix complexMatrix(List<List<Complex>> rows) => ComplexMatrix.fromData(
  rows: rows.length,
  columns: rows.first.length,
  data: rows,
);

/// The largest absolute value, or NaN if there is at least one NaN.
double largest(Iterable<double> values) => values.fold(
  0,
  (current, value) => math.max(current, value.abs()),
);

/// The largest modulus, or NaN if there is at least one NaN.
double largestModulus(Iterable<Complex> values) =>
    largest(values.map((value) => value.abs()));

/// The coefficients of `lead * (x - r_1) * ... * (x - r_n)`.
List<double> coefficientsOf(List<double> roots, {double lead = 1}) {
  var result = [lead];
  for (final root in roots) {
    final next = List<double>.filled(result.length + 1, 0);
    for (var i = 0; i < result.length; ++i) {
      next[i] += result[i];
      next[i + 1] -= result[i] * root;
    }
    result = next;
  }
  return result;
}

/// Rebuilds the monic polynomial from [roots] and returns the largest error of
/// its coefficients. Each error is relative to the sum of the absolute values
/// of the products that make the coefficient (Vieta's formulas), so missing,
/// repeated or wrong roots are detected at any scale.
double vietaError(List<Complex> coefficients, List<Complex> roots) {
  if (roots.length != coefficients.length - 1) {
    return double.infinity;
  }

  var product = [const Complex.fromReal(1)];
  var sizes = [1.0];
  for (final root in roots) {
    final nextProduct = List<Complex>.filled(
      product.length + 1,
      const Complex.zero(),
    );
    final nextSizes = List<double>.filled(product.length + 1, 0);
    for (var i = 0; i < product.length; ++i) {
      nextProduct[i] += product[i];
      nextProduct[i + 1] -= product[i] * root;
      nextSizes[i] += sizes[i];
      nextSizes[i + 1] += sizes[i] * root.abs();
    }
    product = nextProduct;
    sizes = nextSizes;
  }

  return largest(
    Iterable<double>.generate(product.length, (i) {
      final expected = coefficients[i] / coefficients.first;
      final size = math.max(sizes[i], expected.abs());
      return size == 0 ? 0 : (product[i] - expected).abs() / size;
    }),
  );
}

/// The exact determinant of a matrix of integers (Bareiss algorithm).
BigInt exactDeterminant(List<List<int>> rows) {
  final n = rows.length;
  final a = rows.map((row) => row.map(BigInt.from).toList()).toList();
  var sign = BigInt.one;
  var previous = BigInt.one;

  for (var k = 0; k < n - 1; ++k) {
    final pivot = Iterable<int>.generate(
      n - k,
      (i) => i + k,
    ).where((i) => a[i][k] != BigInt.zero).firstOrNull;
    if (pivot == null) {
      return BigInt.zero;
    }
    if (pivot != k) {
      final row = a[k];
      a[k] = a[pivot];
      a[pivot] = row;
      sign = -sign;
    }

    for (var i = k + 1; i < n; ++i) {
      for (var j = k + 1; j < n; ++j) {
        a[i][j] = (a[i][j] * a[k][k] - a[i][k] * a[k][j]) ~/ previous;
      }
    }
    previous = a[k][k];
  }

  return a[n - 1][n - 1] * sign;
}

/// The exact rank of a matrix of integers.
int exactRank(List<List<int>> rows) {
  final a = rows.map((row) => row.map(BigInt.from).toList()).toList();
  var rank = 0;

  for (var c = 0; c < a.first.length && rank < a.length; ++c) {
    final pivot = Iterable<int>.generate(
      a.length - rank,
      (i) => i + rank,
    ).where((i) => a[i][c] != BigInt.zero).firstOrNull;
    if (pivot == null) {
      continue;
    }

    final row = a[rank];
    a[rank] = a[pivot];
    a[pivot] = row;
    for (var i = rank + 1; i < a.length; ++i) {
      final factor = a[i][c];
      for (var j = 0; j < a[i].length; ++j) {
        a[i][j] = a[i][j] * a[rank][c] - a[rank][j] * factor;
      }
    }
    ++rank;
  }

  return rank;
}
