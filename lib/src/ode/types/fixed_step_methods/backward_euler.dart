import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/implicit_utils.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template backward_euler}
/// Implements the backward Euler method (also known as the implicit Euler
/// method) to solve an initial value problem `y' = f(t, y)`. Each step
/// follows the slope at the end of the step, which is unknown:
///
/// ```none
/// y_{n+1} = y_n + h * f(t_{n+1}, y_{n+1})
/// ```
///
/// so each step solves this (usually nonlinear) system for `y_{n+1}` with
/// Newton's method, starting from `y_n`. Each iteration of Newton's method
/// solves the linear system
///
/// ```none
/// (I - h * J) * d = -(z - y_n - h * f(t_{n+1}, z))
/// ```
///
/// where `z` is the current approximation of `y_{n+1}` and `J` is the
/// Jacobian matrix of `f` at `z`, approximated with central differences. The
/// iterations stop when every component of the correction `d` satisfies
/// `|d_i| <= tolerance * (1 + |z_i|)`.
///
///   - The method has order 1, like [ExplicitEuler]: doubling the number of
///   steps only halves the error.
///
///   - It's meant for stiff equations, whose solutions have components that
///   change on very different time scales. The method is stable with any
///   step size when the exact solution decays (for example, `y' = -k * y`
///   decays with any `h > 0`), so the step size only depends on the accuracy
///   required on the slow components. Explicit methods, instead, need steps
///   shorter than the fastest time scale even when it doesn't matter for the
///   accuracy.
///
///   - Each iteration of Newton's method evaluates the equations `2n + 1`
///   times, where `n` is the number of equations, to compute the Jacobian
///   matrix and the residual. A step usually needs a few iterations, so it
///   costs much more than a step of an explicit method.
///
/// On equations that are not stiff, an explicit method such as [RungeKutta4]
/// or [DormandPrince] is much more accurate for the same cost.
///
/// The [solve] method also throws an [OdeException] if Newton's method
/// doesn't converge within [maxIterations] iterations, or if the matrix
/// `I - h * J` is singular. Both usually mean that the step size is too large
/// for the nonlinearity of the equations: try with more steps.
/// {@endtemplate}
final class BackwardEuler extends FixedStepOdeSolver {
  /// {@macro backward_euler}
  ///
  /// {@macro fixed_step_ode_solver}
  ///
  /// The [tolerance] (by default `1.0e-10`) and [maxIterations] (by default
  /// `20`) parameters control Newton's method, which is run at each step.
  ///
  /// Also throws an [OdeException] if [tolerance] is not positive or not
  /// finite, or if [maxIterations] is not positive.
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    required super.start,
    required super.end,
    super.timeVariable,
    super.steps,
    this.tolerance = 1.0e-10,
    this.maxIterations = 20,
  }) {
    if (!tolerance.isFinite || tolerance <= 0) {
      throw const OdeException(
        'The tolerance must be a positive, finite value.',
      );
    }

    if (maxIterations <= 0) {
      throw const OdeException(
        'The maximum number of iterations must be positive.',
      );
    }
  }

  /// The relative accuracy of the solution of the nonlinear system solved at
  /// each step by Newton's method.
  final double tolerance;

  /// The maximum number of iterations of Newton's method at each step.
  final int maxIterations;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is BackwardEuler) {
      return super == other &&
          tolerance == other.tolerance &&
          maxIterations == other.maxIterations;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(super.hashCode, tolerance, maxIterations);

  @override
  OdeSolution solve() => fixedStepSolve(this, stepper: _step);

  /// Solves `z = values + stepSize * f(time + stepSize, z)` for `z` with
  /// Newton's method, starting from `z = values`.
  List<double> _step({
    required OdeFunction function,
    required double time,
    required List<double> values,
    required double stepSize,
    required List<double> firstSlope,
  }) {
    final nextTime = time + stepSize;
    final next = List<double>.of(values);

    for (var iteration = 0; iteration < maxIterations; ++iteration) {
      final slope = function(nextTime, next);
      final residual = List<double>.generate(
        next.length,
        (i) => values[i] + stepSize * slope[i] - next[i],
      );

      if (!residual.every((value) => value.isFinite)) {
        throw OdeException(
          "Couldn't evaluate the equations at $timeVariable = $nextTime "
          'with the values $next, while solving the step from '
          '$timeVariable = $time. Try with more steps.',
        );
      }

      final solveLinear = shiftedJacobianSolver(
        jacobian: odeJacobian(function: function, time: nextTime, values: next),
        factor: stepSize,
      );

      if (solveLinear == null) {
        throw OdeException(
          'The matrix I - h * J of the step from $timeVariable = $time is '
          'singular or not finite. Try with more steps.',
        );
      }

      final correction = solveLinear(residual);
      var hasConverged = true;
      for (var i = 0; i < next.length; ++i) {
        next[i] += correction[i];
        if (correction[i].abs() > tolerance * (1 + next[i].abs())) {
          hasConverged = false;
        }
      }

      if (hasConverged) {
        return next;
      }
    }

    throw OdeException(
      "Newton's method didn't converge in $maxIterations iterations on the "
      'step from $timeVariable = $time to $timeVariable = $nextTime. The '
      'step size (${stepSize.abs()}) may be too large for the equations: try '
      'with more steps.',
    );
  }
}
