import 'dart:math' as math;

import 'package:equations/equations.dart';

/// The sufficient decrease parameter of the line search (the Armijo
/// condition). This is the value recommended by Dennis and Schnabel.
const _sufficientDecrease = 1.0e-4;

/// The line search gives up when the step would change each coordinate by
/// less than this value (relative to the size of the coordinate), because the
/// new point would be almost equal to the current one.
const _minimumRelativeStep = 1.0e-14;

/// Returns the Euclidean norm of [values].
double euclideanNorm(List<double> values) =>
    math.sqrt(values.fold(0, (sum, value) => sum + value * value));

/// Returns whether [a] and [b] have the same length and the same items in the
/// same order.
bool sameItems<T>(List<T> a, List<T> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; ++i) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// Solves `J * d = -F` and returns the Newton direction `d`, where [jacobian]
/// is `J` and [values] is `F`, both evaluated at [point].
///
/// Throws a [NonlinearSystemException] if [jacobian] contains NaN or infinite
/// values, or if it is singular.
List<double> newtonDirection({
  required RealMatrix jacobian,
  required List<double> values,
  required List<double> point,
}) {
  if (!jacobian.flattenData.every((value) => value.isFinite)) {
    throw NonlinearSystemException(
      'The Jacobian matrix at $point contains NaN or infinite values.',
    );
  }

  try {
    return LUSolver(
      matrix: jacobian,
      knownValues: values.map((value) => -value).toList(),
    ).solve();
  } on SystemSolverException {
    throw NonlinearSystemException(
      'The Jacobian matrix at $point is singular, so the next step cannot be '
      'computed. Try with a different initial guess.',
    );
  }
}

/// Searches a step length `lambda` along [direction] such that the new point
/// `point + lambda * direction` sufficiently decreases the merit function
/// `f(x) = 0.5 * ||F(x)||^2`, where `F` is [function] and [values] is
/// `F(point)`.
///
/// The full step (`lambda = 1`) is tried first. When it's not accepted,
/// `lambda` is reduced by minimizing a quadratic model of the merit function,
/// keeping the new value between `0.1 * lambda` and `0.5 * lambda`. When the
/// function cannot be evaluated at the new point (it is NaN or infinite),
/// `lambda` is halved.
///
/// A step is accepted when it satisfies the Armijo condition
///
/// ```none
/// f(point + lambda * direction) <= (1 - 2 * alpha * lambda) * f(point)
/// ```
///
/// with `alpha = 1e-4`. This form of the condition assumes that [direction]
/// solves `J * d = -F`, as the Newton and Broyden directions do.
///
/// Returns the new point, the function values at that point and the accepted
/// step length, or `null` if no step is accepted before the step becomes so
/// short that each coordinate changes by less than `1e-14 * max(1, |x_i|)`.
({List<double> point, List<double> values, double stepLength})?
backtrackingLineSearch({
  required List<double> Function(List<double> point) function,
  required List<double> point,
  required List<double> values,
  required List<double> direction,
}) {
  final merit = _merit(values);

  // The largest change of a coordinate (relative to its size) made by the
  // full step. The step length is never smaller than the one that would
  // change all coordinates by less than the minimum relative step.
  final relativeSize = List<double>.generate(
    point.length,
    (i) => direction[i].abs() / math.max(point[i].abs(), 1),
  ).reduce(math.max);
  final minimumStepLength = _minimumRelativeStep / relativeSize;

  var stepLength = 1.0;
  while (stepLength >= minimumStepLength) {
    final trialPoint = List<double>.generate(
      point.length,
      (i) => point[i] + stepLength * direction[i],
    );
    final trialValues = function(trialPoint);
    final trialMerit = _merit(trialValues);

    // A NaN merit makes the comparison false, so the step is rejected
    if (trialMerit <= (1 - 2 * _sufficientDecrease * stepLength) * merit) {
      return (point: trialPoint, values: trialValues, stepLength: stepLength);
    }

    if (trialMerit.isFinite) {
      // Minimum of the quadratic that interpolates f(point), its slope along
      // the direction (which is -2 * f(point)) and f(trialPoint). Since the
      // step was rejected, the denominator is positive.
      final quadraticMinimum =
          merit *
          stepLength *
          stepLength /
          (trialMerit - merit + 2 * merit * stepLength);

      stepLength = quadraticMinimum.clamp(0.1 * stepLength, 0.5 * stepLength);
    } else {
      stepLength *= 0.5;
    }
  }

  return null;
}

/// The merit function `0.5 * ||values||^2` minimized by the line search.
double _merit(List<double> values) =>
    0.5 * values.fold<double>(0, (sum, value) => sum + value * value);

/// Solves the given [system] with Newton's method or, when [broydenUpdates] is
/// `true`, with Broyden's method. Both methods move along the direction `d`
/// that solves `J * d = -F`, using [backtrackingLineSearch] to choose the step
/// length, and they only differ in the matrix `J`:
///
///  - Newton's method evaluates the Jacobian matrix on each step;
///
///  - Broyden's method evaluates the Jacobian matrix at the initial guess and
///    then updates it on each step with a rank-one correction (the "good"
///    Broyden update), which doesn't evaluate the functions again. The
///    approximation is replaced by the Jacobian matrix evaluated at the
///    current point when it is singular, when the line search fails or when
///    the step is so small that the algorithm would stop, so that the
///    approximation never makes the method fail or stop early.
///
/// The algorithm stops when `||F||` is smaller than or equal to the tolerance
/// of [system], or when `||d||` (computed with the actual Jacobian matrix) is
/// smaller than or equal to `tolerance * max(1, ||x||)`. In the second case,
/// the full step is taken unless rounding errors make `||F||` larger.
///
/// Throws a [NonlinearSystemException] if the functions can't be evaluated at
/// the initial guess, or if the Jacobian matrix evaluated at a point contains
/// NaN or infinite values, is singular, or gives a direction along which the
/// line search fails.
NonLinearSystemResult iterativeSolve(
  NonLinearSystem system, {
  required bool broydenUpdates,
}) {
  var point = List<double>.of(system.initialGuess);
  var values = system.evaluateOn(point);

  if (!values.every((value) => value.isFinite)) {
    throw NonlinearSystemException(
      "Couldn't evaluate the functions at the initial guess $point. The "
      'values are $values.',
    );
  }

  final size = point.length;
  final guesses = <List<double>>[];
  var residual = euclideanNorm(values);
  var converged = residual <= system.tolerance;

  // The matrix J in row-major order, or null when the Jacobian matrix has to
  // be evaluated at the current point. The matrix is "exact" when it is the
  // Jacobian matrix evaluated at the current point rather than a Broyden
  // approximation.
  List<double>? jacobian;
  var exact = false;

  while (!converged && guesses.length < system.maxSteps) {
    if (jacobian == null || !broydenUpdates) {
      jacobian = List.of(system.evaluateJacobianOn(point).flattenData);
      exact = true;
    }

    final List<double> direction;
    try {
      direction = newtonDirection(
        jacobian: RealMatrix.fromFlattenedData(
          rows: size,
          columns: size,
          data: jacobian,
        ),
        values: values,
        point: point,
      );
    } on NonlinearSystemException {
      if (exact) {
        rethrow;
      }

      jacobian = null;
      continue;
    }

    // The point is a solution up to the given tolerance. The full step is
    // still taken, because it's very accurate this close to the solution,
    // unless rounding errors make the norm of the functions larger.
    if (euclideanNorm(direction) <=
        system.tolerance * math.max(1, euclideanNorm(point))) {
      if (!exact) {
        jacobian = null;
        continue;
      }

      final nextPoint = List<double>.generate(
        size,
        (i) => point[i] + direction[i],
      );
      final nextResidual = euclideanNorm(system.evaluateOn(nextPoint));

      if (nextResidual <= residual) {
        point = nextPoint;
        residual = nextResidual;
        guesses.add(point);
      }

      converged = true;
      break;
    }

    final step = backtrackingLineSearch(
      function: system.evaluateOn,
      point: point,
      values: values,
      direction: direction,
    );

    if (step == null) {
      if (exact) {
        throw NonlinearSystemException(
          "The line search couldn't reduce the norm of the functions at "
          '$point, which may be close to a local minimum of the norm rather '
          'than a solution. Try with a different initial guess.',
        );
      }

      jacobian = null;
      continue;
    }

    if (broydenUpdates) {
      // The good Broyden update: J += ((y - J*s) * s^T) / (s^T * s), where
      // s is the step and y is the change of the functions values
      final s = List<double>.generate(size, (i) => step.point[i] - point[i]);
      final squaredNorm = s.fold<double>(
        0,
        (sum, value) => sum + value * value,
      );

      for (var i = 0; i < size; ++i) {
        var product = 0.0;
        for (var j = 0; j < size; ++j) {
          product += jacobian[i * size + j] * s[j];
        }

        final factor = (step.values[i] - values[i] - product) / squaredNorm;
        for (var j = 0; j < size; ++j) {
          jacobian[i * size + j] += factor * s[j];
        }
      }

      exact = false;
    }

    point = step.point;
    values = step.values;
    residual = euclideanNorm(values);
    guesses.add(point);

    converged = residual <= system.tolerance;
  }

  // The initial guess is the only guess when the algorithm didn't move
  if (guesses.isEmpty) {
    guesses.add(point);
  }

  return (
    solution: point,
    guesses: guesses,
    residual: residual,
    converged: converged,
  );
}
