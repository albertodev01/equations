import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';

/// {@template levenberg_marquardt}
/// Implements the Levenberg-Marquardt method to solve a system of nonlinear
/// equations `F(x) = 0`. It minimizes `||F(x)||^2` and it's more robust than
/// [NewtonSystem] and [Broyden], at the cost of more steps when the initial
/// guess is far from a solution.
///
///   - On each step, the method solves the linear system
///   `(J^T * J + mu * I) * d = -J^T * F(x_n)`, where `J` is the Jacobian
///   matrix of `F` evaluated at `x_n`, and moves to `x_{n+1} = x_n + d`.
///
///   - Because `mu` is positive, the linear system has a solution even when
///   the Jacobian matrix is singular, so the method doesn't fail where
///   [NewtonSystem] does.
///
///   - The Jacobian matrix doesn't have to be given: it's approximated
///   numerically with [evaluateJacobianOn].
///
///   - The method is not guaranteed to converge to a solution: it can reach a
///   point that is not a solution but where `||F||` cannot be reduced anymore
///   (a local minimum of `||F||`). This also happens when the system has no
///   solution: the method then stops close to a point where `||F||` is
///   minimum.
///
/// The [solve] method throws a [NonlinearSystemException] if:
///   - the functions evaluated at the initial guess are NaN or infinite;
///   - the Jacobian matrix contains NaN or infinite values;
///   - the step becomes too small to reduce `||F||` at a point that is not a
///   solution (a local minimum of `||F||`).
/// {@endtemplate}
final class LevenbergMarquardt extends NonLinearSystem {
  /// {@macro levenberg_marquardt}
  ///
  /// {@macro nonlinear_system}
  new({
    required super.functions,
    required super.variables,
    required super.initialGuess,
    super.tolerance = 1.0e-10,
    super.maxSteps = 100,
  });

  /// The initial damping factor is this value times the largest item on the
  /// diagonal of `J^T * J`.
  static const _initialDampingScale = 1.0e-3;

  /// Solves the system with the damping factor update of Nielsen:
  ///
  ///  - an accepted step multiplies `mu` by `max(1/3, 1 - (2 * rho - 1)^3)`,
  ///    where `rho` is the ratio between the actual and the predicted
  ///    reduction of `0.5 * ||F||^2`;
  ///
  ///  - a rejected step (`rho <= 0`) multiplies `mu` by a growth factor, which
  ///    starts at 2 and doubles on each consecutive rejection.
  @override
  NonLinearSystemResult solve() {
    var point = List<double>.of(initialGuess);
    var values = evaluateOn(point);

    if (!values.every((value) => value.isFinite)) {
      throw NonlinearSystemException(
        "Couldn't evaluate the functions at the initial guess $point. The "
        'values are $values.',
      );
    }

    final size = point.length;
    final guesses = <List<double>>[];
    var residual = NonLinearSystemUtils.euclideanNorm(values);
    var converged = residual <= tolerance;

    // The damping factor is negative until the first Jacobian matrix is
    // evaluated
    var damping = -1.0;
    var growth = 2.0;

    while (!converged && guesses.length < maxSteps) {
      final jacobian = evaluateJacobianOn(point);
      final data = jacobian.flattenData;

      if (!data.every((value) => value.isFinite)) {
        throw NonlinearSystemException(
          'The Jacobian matrix at $point contains NaN or infinite values.',
        );
      }

      final gradient = List<double>.generate(
        size,
        (j) => List<double>.generate(
          size,
          (i) => data[i * size + j] * values[i],
        ).fold(0, (sum, value) => sum + value),
      );
      final normal = List<double>.generate(size * size, (k) {
        final (row, column) = (k ~/ size, k % size);

        return List<double>.generate(
          size,
          (i) => data[i * size + row] * data[i * size + column],
        ).fold(0, (sum, value) => sum + value);
      });

      if (damping < 0) {
        damping = _initialDamping(normal, size);
      }

      final threshold =
          tolerance * math.max(1, NonLinearSystemUtils.euclideanNorm(point));

      ({List<double> point, List<double> values})? step;
      while (step == null) {
        final direction = _dampedDirection(normal, gradient, damping, size);

        if (direction == null) {
          damping = damping > 0 ? damping * growth : _initialDampingScale;
          growth *= 2;
          continue;
        }

        if (NonLinearSystemUtils.euclideanNorm(direction) <= threshold) {
          final newton = _smallNewtonStep(
            jacobian: jacobian,
            values: values,
            point: point,
            threshold: threshold,
          );

          final nextValues = evaluateOn(newton);
          final nextResidual = NonLinearSystemUtils.euclideanNorm(nextValues);

          if (nextResidual <= residual) {
            point = newton;
            residual = nextResidual;
            guesses.add(point);
          }

          converged = true;
          break;
        }

        final trialPoint = List<double>.generate(
          size,
          (i) => point[i] + direction[i],
        );
        final trialValues = evaluateOn(trialPoint);
        final actual = _merit(values) - _merit(trialValues);
        final mu = damping;
        final predicted =
            0.5 *
            List<double>.generate(
              size,
              (i) => direction[i] * (mu * direction[i] - gradient[i]),
            ).fold<double>(0, (sum, value) => sum + value);
        final ratio = actual / predicted;

        if (ratio > 0) {
          step = (point: trialPoint, values: trialValues);
          final cube = math.pow(2 * ratio - 1, 3);
          damping *= math.max(1 / 3, 1 - cube);
          growth = 2;
        } else {
          damping *= growth;
          growth *= 2;
        }
      }

      if (step == null) {
        break;
      }

      point = step.point;
      values = step.values;
      residual = NonLinearSystemUtils.euclideanNorm(values);
      guesses.add(point);

      converged = residual <= tolerance;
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

  /// Returns the initial damping factor, which is proportional to the largest
  /// item on the diagonal of [normal] (or `1e-3` when the diagonal is zero).
  static double _initialDamping(List<double> normal, int size) {
    final largest = List<double>.generate(
      size,
      (i) => normal[i * size + i],
    ).reduce(math.max);

    return _initialDampingScale * (largest > 0 ? largest : 1);
  }

  /// Solves `(normal + damping * I) * d = -gradient` and returns `d`, or `null`
  /// when the matrix is numerically singular or `d` is not finite.
  static List<double>? _dampedDirection(
    List<double> normal,
    List<double> gradient,
    double damping,
    int size,
  ) {
    List<double>? direction;
    try {
      direction = LUSolver(
        matrix: RealMatrix.fromFlattenedData(
          rows: size,
          columns: size,
          data: List<double>.generate(
            size * size,
            (k) => k ~/ size == k % size ? normal[k] + damping : normal[k],
          ),
        ),
        knownValues: gradient.map((value) => -value).toList(),
      ).solve();
    } on SystemSolverException {
      // The matrix is singular or nearly singular
    }

    if (direction != null && direction.every((value) => value.isFinite)) {
      return direction;
    }

    return damping.isFinite ? null : List<double>.filled(size, 0);
  }

  /// Called when the damped step is too small to reduce `||F||`: returns the
  /// point reached with the full Newton step if that step is small too, which
  /// means that [point] is a solution up to rounding errors.
  static List<double> _smallNewtonStep({
    required RealMatrix jacobian,
    required List<double> values,
    required List<double> point,
    required double threshold,
  }) {
    List<double>? direction;
    try {
      direction = NonLinearSystemUtils.newtonDirection(
        jacobian: jacobian,
        values: values,
        point: point,
      );
    } on NonlinearSystemException {
      // The Jacobian matrix is singular
    }

    if (direction == null ||
        NonLinearSystemUtils.euclideanNorm(direction) > threshold) {
      throw NonlinearSystemException(
        "The norm of the functions at $point can't be reduced anymore, so the "
        'point is close to a local minimum of the norm rather than a solution. '
        'Try with a different initial guess.',
      );
    }

    final newton = direction;
    return List<double>.generate(
      point.length,
      (i) => point[i] + newton[i],
    );
  }

  /// The merit function `0.5 * ||values||^2` minimized by the algorithm.
  static double _merit(List<double> values) =>
      0.5 * values.fold<double>(0, (sum, value) => sum + value * value);
}
