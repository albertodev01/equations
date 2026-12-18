import 'dart:math' as math;

import 'package:equations/equations.dart';

/// {@template ode_solution}
/// The solution of a system of ordinary differential equations, computed at a
/// sequence of times. This is the result of [OdeSolver.solve]:
///
///  - [times] contains the values of the independent variable at which the
///    solution has been computed. The first one is [OdeSolver.start] and the
///    last one is [OdeSolver.end];
///  - [values] contains the solution at each time: `values[i]` has a value
///    for each variable (in the same order of [OdeSolver.variables]) at
///    `times[i]`, so it is a list with a single value when there is a single
///    equation. The first item is equal to [OdeSolver.initialValues];
///  - [derivatives] contains the derivative of each variable at each time,
///    in the same order of [values];
///  - [evaluations] is the number of times the equations have been evaluated
///    (each evaluation computes all the equations at a single point), which
///    measures the cost of the algorithm.
///
/// The solution between two consecutive times is computed by [evaluateAt],
/// which is useful with an [AdaptiveOdeSolver] because its times are not
/// equally spaced:
///
/// ```dart
/// final solution = DormandPrince(
///   equations: ['-2*t*y'],
///   variables: ['y'],
///   initialValues: [1],
///   start: 0,
///   end: 2,
/// ).solve();
///
/// // About [0.7788], which is exp(-0.25)
/// print(solution.evaluateAt(0.5));
/// ```
/// {@endtemplate}
final class OdeSolution {
  /// {@macro ode_solution}
  ///
  /// The lists are copied, so changing them later doesn't change the
  /// solution.
  ///
  /// Throws an [OdeException] if:
  ///   - [times] contains less than two values, or
  ///   - [times] is not strictly increasing or strictly decreasing, or
  ///   - [values] or [derivatives] don't have a list for each time, or
  ///   - the lists in [values] and [derivatives] don't all have the same
  ///     (positive) length.
  new({
    required List<double> times,
    required List<List<double>> values,
    required List<List<double>> derivatives,
    required int evaluations,
  }) : this._(
         times: times,
         values: values,
         derivatives: derivatives,
         evaluations: evaluations,
         denseOutput: null,
       );

  new _({
    required List<double> times,
    required List<List<double>> values,
    required List<List<double>> derivatives,
    required this.evaluations,
    required this._denseOutput,
  }) : times = List.unmodifiable(times),
       values = List.unmodifiable(values.map(List<double>.unmodifiable)),
       derivatives = List.unmodifiable(
         derivatives.map(List<double>.unmodifiable),
       ) {
    if (times.length < 2) {
      throw const OdeException('There must be at least two times.');
    }

    final direction = times[1] - times[0];
    for (var i = 1; i < times.length; ++i) {
      final difference = times[i] - times[i - 1];

      if (!(difference * direction > 0)) {
        throw const OdeException(
          'The times must be strictly increasing or strictly decreasing.',
        );
      }
    }

    if (values.length != times.length || derivatives.length != times.length) {
      throw OdeException(
        'There must be ${times.length} values and derivatives (one for each '
        'time) but there are ${values.length} values and '
        '${derivatives.length} derivatives.',
      );
    }

    final variables = values.first.length;
    if (variables == 0 ||
        !values.every((list) => list.length == variables) ||
        !derivatives.every((list) => list.length == variables)) {
      throw const OdeException(
        'The values and the derivatives at each time must be non-empty lists '
        'with the same length.',
      );
    }
  }

  /// The values of the independent variable at which the solution has been
  /// computed, which are strictly increasing (or strictly decreasing, when
  /// the equations have been integrated backwards). This list cannot be
  /// modified.
  final List<double> times;

  /// The value of each variable at each time: `values[i]` contains the
  /// solution at `times[i]`. This list cannot be modified.
  final List<List<double>> values;

  /// The derivative of each variable at each time: `derivatives[i]` contains
  /// the right-hand sides of the equations evaluated at `times[i]` and
  /// `values[i]`. This list cannot be modified.
  final List<List<double>> derivatives;

  /// The number of times the equations have been evaluated to compute the
  /// solution.
  final int evaluations;

  /// The coefficients `q_1, ..., q_m` of the polynomial
  /// `y(t_i + s * h) = y_i + s * q_1 + s^2 * q_2 + ... + s^m * q_m` that
  /// interpolates the solution on each interval from `times[i]` to
  /// `times[i + 1]`, or `null` to use cubic Hermite interpolation.
  final List<List<List<double>>>? _denseOutput;

  /// Returns the value of each variable when the independent variable is
  /// equal to [time], which must be between the first and the last value of
  /// [times] (included).
  ///
  /// When [time] is one of the [times], the corresponding [values] are
  /// returned. Otherwise, the solution is interpolated between the two
  /// closest times `t_0` and `t_1` with the cubic Hermite polynomial that
  /// matches the values and the derivatives at both ends. With
  /// `h = t_1 - t_0` and `s = (time - t_0) / h`, it is
  ///
  /// ```none
  /// y(time) = (2s^3 - 3s^2 + 1) * y_0 + (s^3 - 2s^2 + s) * h * y'_0 +
  ///           (3s^2 - 2s^3) * y_1 + (s^3 - s^2) * h * y'_1
  /// ```
  ///
  /// The interpolation error is proportional to `h^4`, which is the same
  /// order as the error of the methods of order 4 (such as [RungeKutta4]) and
  /// a higher order than the error of the other methods.
  ///
  /// The only exception is [DormandPrince], whose order is 5 and whose steps
  /// are usually long: its solution is interpolated with the continuous
  /// extension of order 4 of the method, a polynomial of degree 4 computed
  /// from the slopes of each step, which is much more accurate than cubic
  /// Hermite interpolation on long steps.
  ///
  /// Throws an [OdeException] if [time] is NaN or outside of the interval
  /// covered by [times].
  List<double> evaluateAt(double time) {
    final first = times.first;
    final last = times.last;

    if (!(time >= math.min(first, last) && time <= math.max(first, last))) {
      throw OdeException(
        'The time $time is outside the interval of the solution, from $first '
        'to $last.',
      );
    }

    // Binary search of the two consecutive times around the given one, which
    // are such that times[low] <= time <= times[high] when the times are
    // increasing (with reversed inequalities when they are decreasing).
    final isIncreasing = last > first;
    var low = 0;
    var high = times.length - 1;
    while (high - low > 1) {
      final middle = (low + high) ~/ 2;
      final isBefore = isIncreasing
          ? times[middle] <= time
          : times[middle] >= time;

      if (isBefore) {
        low = middle;
      } else {
        high = middle;
      }
    }

    if (time == times[low]) {
      return List.of(values[low]);
    }

    if (time == times[high]) {
      return List.of(values[high]);
    }

    final h = times[high] - times[low];
    final s = (time - times[low]) / h;

    final denseOutput = _denseOutput;
    if (denseOutput != null) {
      final coefficients = denseOutput[low];

      return List<double>.generate(values[low].length, (k) {
        // Horner's method on s * (q_1 + s * (q_2 + ... + s * q_m))
        var sum = 0.0;
        for (var j = coefficients.length - 1; j >= 0; --j) {
          sum = sum * s + coefficients[j][k];
        }

        return values[low][k] + s * sum;
      });
    }
    final s2 = s * s;
    final s3 = s2 * s;

    final startValue = 2 * s3 - 3 * s2 + 1;
    final startSlope = (s3 - 2 * s2 + s) * h;
    final endValue = 3 * s2 - 2 * s3;
    final endSlope = (s3 - s2) * h;

    return List<double>.generate(
      values[low].length,
      (k) =>
          startValue * values[low][k] +
          startSlope * derivatives[low][k] +
          endValue * values[high][k] +
          endSlope * derivatives[high][k],
    );
  }
}

/// Returns an [OdeSolution] whose solution between `times[i]` and
/// `times[i + 1]` is the polynomial
///
/// ```none
/// y(times[i] + s * h) = values[i] + s * q_1 + s^2 * q_2 + ... + s^m * q_m
/// ```
///
/// where `h = times[i + 1] - times[i]` and `q_1, ..., q_m` are the vectors in
/// `denseOutput[i]`, instead of the cubic Hermite polynomial. This function
/// is not exported by the package: it's used by the solvers that have their
/// own continuous extension.
OdeSolution denseOdeSolution({
  required List<double> times,
  required List<List<double>> values,
  required List<List<double>> derivatives,
  required int evaluations,
  required List<List<List<double>>> denseOutput,
}) {
  if (denseOutput.length != times.length - 1) {
    throw OdeException(
      'There must be ${times.length - 1} dense output polynomials (one for '
      'each interval) but there are ${denseOutput.length}.',
    );
  }

  return OdeSolution._(
    times: times,
    values: values,
    derivatives: derivatives,
    evaluations: evaluations,
    denseOutput: List.unmodifiable(denseOutput),
  );
}

/// Returns a copy of [solution] whose number of evaluations is [evaluations],
/// with the same interpolation. This function is not exported by the
/// package: it's used by the solvers that solve many initial value problems
/// to get a single solution, such as [ShootingMethod], to count all their
/// evaluations.
OdeSolution withEvaluations(OdeSolution solution, int evaluations) =>
    OdeSolution._(
      times: solution.times,
      values: solution.values,
      derivatives: solution.derivatives,
      evaluations: evaluations,
      denseOutput: solution._denseOutput,
    );
