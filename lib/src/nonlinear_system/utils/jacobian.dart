import 'dart:math' as math;

import 'package:equations/equations.dart';

/// The cube root of the machine epsilon (2^-52), which is the best step size
/// for the central difference formula. This is the same step size used by
/// [NonLinear.evaluateDerivativeOn].
final _derivativeStep = math.pow(2.220446049250313e-16, 1 / 3) as double;

/// Approximates the Jacobian matrix of [function] at the given [point].
///
/// The [function] maps a vector of `n` values to a vector of `m` values, so
/// the Jacobian is a `m x n` matrix whose entry `(i, j)` is the partial
/// derivative of the i-th component of [function] with respect to the j-th
/// variable. For example, the Jacobian of `F(x, y) = (x^2 + y^2, x*y)` is:
///
/// ```none
/// | 2x  2y |
/// |  y   x |
/// ```
///
/// Each column is approximated with the central difference formula
///
/// ```none
/// J(i, j) = (F_i(x + h*e_j) - F_i(x - h*e_j)) / (2h)
/// ```
///
/// where `e_j` is the j-th unit vector. The step size `h` is the cube root of
/// the machine epsilon (about `6e-6`), multiplied by `|x_j|` when `|x_j| > 1`
/// so that it is not too small compared with `x_j`. The formula uses the
/// actual distance between `x_j + h` and `x_j - h` as they're stored in a
/// [double], which removes the rounding error of the step itself.
///
/// The function is evaluated `2n` times and [point] is not modified. The
/// returned matrix contains `NaN` or infinite values if [function] does (for
/// example, `sqrt(x)` evaluated around `x = 0`), so callers must check them.
///
/// The [point] must not be empty and [function] must always return a non-empty
/// list with the same length.
RealMatrix numericalJacobian(
  List<double> Function(List<double> point) function,
  List<double> point,
) {
  final columns = List<List<double>>.generate(point.length, (j) {
    final h = _derivativeStep * math.max(point[j].abs(), 1.0);

    final upperPoint = List<double>.of(point);
    final lowerPoint = List<double>.of(point);
    upperPoint[j] += h;
    lowerPoint[j] -= h;

    final upper = function(upperPoint);
    final lower = function(lowerPoint);
    final distance = upperPoint[j] - lowerPoint[j];

    return List<double>.generate(
      upper.length,
      (i) => (upper[i] - lower[i]) / distance,
    );
  });

  final rows = columns.first.length;

  return RealMatrix.fromFlattenedData(
    rows: rows,
    columns: point.length,
    data: List<double>.generate(
      rows * point.length,
      (index) => columns[index % point.length][index ~/ point.length],
    ),
  );
}
