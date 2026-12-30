import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/jacobian.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';

/// Solves a system of linear equations whose matrix has already been
/// factorized: it returns the solution `x` of `Ax = b`, where `b` is
/// [knownValues], which must contain only finite values.
typedef LinearSolver = List<double> Function(List<double> knownValues);

/// Approximates the Jacobian matrix of the equations [function] with respect
/// to the variables, when the independent variable is equal to [time] and
/// the variables are equal to [values]. The entry `(i, j)` is the partial
/// derivative of the i-th equation with respect to the j-th variable.
///
/// The derivatives are approximated with central differences (see
/// [numericalJacobian]), so [function] is evaluated `2n` times, where `n` is
/// the number of variables. The matrix contains NaN or infinite values when
/// [function] does.
RealMatrix odeJacobian({
  required OdeFunction function,
  required double time,
  required List<double> values,
}) => numericalJacobian((point) => function(time, point), values);

/// Factorizes the matrix `I - factor * J`, where `I` is the identity matrix
/// and `J` is [jacobian], and returns a [LinearSolver] for it.
///
/// This is the matrix of the linear systems solved by the implicit methods:
/// it's close to the identity when [factor] (which is proportional to the
/// step size) is small. Returns `null` when the matrix contains NaN or
/// infinite values, or when it's singular or nearly singular.
LinearSolver? shiftedJacobianSolver({
  required RealMatrix jacobian,
  required double factor,
}) {
  final n = jacobian.rowCount;
  final data = List<double>.generate(n * n, (index) {
    final i = index ~/ n;
    final j = index % n;
    final identity = i == j ? 1.0 : 0.0;

    return identity - factor * jacobian(i, j);
  });

  if (!data.every((value) => value.isFinite)) {
    return null;
  }

  // Scaling the rows, so that a large difference between the time scales of
  // the variables isn't mistaken for a singular matrix.
  final scales = List<double>.generate(n, (i) {
    final largest = data
        .getRange(n * i, n * (i + 1))
        .fold<double>(0, (current, value) => math.max(current, value.abs()));
    return largest == 0 ? 1 : largest;
  });
  for (var k = 0; k < data.length; ++k) {
    data[k] /= scales[k ~/ n];
  }

  final solver = LUSolver(
    matrix: RealMatrix.fromFlattenedData(rows: n, columns: n, data: data),
    knownValues: List<double>.filled(n, 0),
  );

  try {
    solver.solve();
  } on SystemSolverException {
    return null;
  }

  return (knownValues) => solver.solveFor(
    List<double>.generate(n, (i) => knownValues[i] / scales[i]),
  );
}
