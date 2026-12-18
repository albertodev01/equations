/// The right-hand side `f(t, y)` of a system of ODEs: given the time and the
/// values of the variables, it returns the derivative of each variable.
typedef OdeFunction = List<double> Function(double time, List<double> values);

/// {@template butcher_tableau}
/// The coefficients of an explicit Runge-Kutta method with `s` stages, which
/// are usually written in a table (the Butcher tableau):
///
/// ```none
/// c_1 |
/// c_2 | a_21
/// c_3 | a_31  a_32
///  .  |  .     .    .
/// c_s | a_s1  a_s2  ...  a_s,s-1
/// ----+--------------------------
///     | b_1   b_2   ...  b_s-1   b_s
/// ```
///
/// A step of size `h` from the point `(t, y)` computes the slopes
///
/// ```none
/// k_i = f(t + c_i * h, y + h * (a_i1 * k_1 + ... + a_i,i-1 * k_i-1))
/// ```
///
/// for `i = 1, ..., s` and then moves to the point
///
/// ```none
/// y + h * (b_1 * k_1 + ... + b_s * k_s)
/// ```
///
/// Each slope only depends on the previous ones, so the method is explicit.
/// {@endtemplate}
final class ButcherTableau {
  /// {@macro butcher_tableau}
  ///
  /// The i-th row of [a] contains the `i` coefficients `a_i1, ..., a_i,i-1`,
  /// so the first row is empty. The lists [a], [b] and [c] must have the same
  /// length, which is the number of stages.
  const new({
    required this.a,
    required this.b,
    required this.c,
  });

  /// Euler's method, of order 1.
  static const euler = ButcherTableau(
    a: [[]],
    b: [1],
    c: [0],
  );

  /// Heun's method (the explicit trapezoidal rule), of order 2.
  static const heun = ButcherTableau(
    a: [
      [],
      [1],
    ],
    b: [1 / 2, 1 / 2],
    c: [0, 1],
  );

  /// The explicit midpoint method, of order 2.
  static const midpoint = ButcherTableau(
    a: [
      [],
      [1 / 2],
    ],
    b: [0, 1],
    c: [0, 1 / 2],
  );

  /// The classic fourth-order Runge-Kutta method.
  static const rungeKutta4 = ButcherTableau(
    a: [
      [],
      [1 / 2],
      [0, 1 / 2],
      [0, 0, 1],
    ],
    b: [1 / 6, 1 / 3, 1 / 3, 1 / 6],
    c: [0, 1 / 2, 1 / 2, 1],
  );

  /// The coefficients `a_ij` that define the point where each slope is
  /// evaluated: the i-th row contains `i` values.
  final List<List<double>> a;

  /// The weights `b_i` of the slopes in the final combination.
  final List<double> b;

  /// The fractions `c_i` of the step at which the slopes are evaluated.
  final List<double> c;

  /// The number of stages, which is the number of times the function is
  /// evaluated on each step.
  int get stages => b.length;

  /// Computes the slopes `k_1, ..., k_s` of a step of size [stepSize] from
  /// [values] at [time], evaluating [function] once per stage.
  ///
  /// When [firstSlope] is given, it is used as `k_1 = f(time, values)` and
  /// [function] is evaluated once less. This avoids evaluating the function
  /// again when `k_1` is already known (for example, because it was the last
  /// slope of the previous step).
  List<List<double>> slopes({
    required OdeFunction function,
    required double time,
    required List<double> values,
    required double stepSize,
    List<double>? firstSlope,
  }) {
    final slopes = [firstSlope ?? function(time, values)];

    for (var i = 1; i < stages; ++i) {
      final stageValues = combine(
        values: values,
        slopes: slopes,
        weights: a[i],
        stepSize: stepSize,
      );

      slopes.add(function(time + c[i] * stepSize, stageValues));
    }

    return slopes;
  }

  /// Returns `values + stepSize * (weights_1 * k_1 + ... + weights_m * k_m)`,
  /// where `k_i` are the first `m` [slopes] of a step and `m` is the length of
  /// [weights].
  ///
  /// The terms whose weight is zero are skipped, so the result doesn't change
  /// when zeros are appended to [weights]. This is why the last stage of a
  /// method whose last row of [a] is equal to [b] (except for a trailing zero)
  /// is evaluated exactly at the values returned by [step].
  static List<double> combine({
    required List<double> values,
    required List<List<double>> slopes,
    required List<double> weights,
    required double stepSize,
  }) => List<double>.generate(values.length, (k) {
    var sum = 0.0;
    for (var i = 0; i < weights.length; ++i) {
      if (weights[i] != 0) {
        sum += weights[i] * slopes[i][k];
      }
    }

    return values[k] + stepSize * sum;
  });

  /// Makes a step of size [stepSize] from [values] at [time] and returns the
  /// values at `time + stepSize`. The optional [firstSlope] is passed to
  /// [slopes].
  List<double> step({
    required OdeFunction function,
    required double time,
    required List<double> values,
    required double stepSize,
    List<double>? firstSlope,
  }) => combine(
    values: values,
    slopes: slopes(
      function: function,
      time: time,
      values: values,
      stepSize: stepSize,
      firstSlope: firstSlope,
    ),
    weights: b,
    stepSize: stepSize,
  );
}
