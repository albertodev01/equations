import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/implicit_utils.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// The square root of the machine epsilon (2^-52), which is the best step size
/// for the forward difference formula.
const _derivativeStep = 1.4901161193847656e-8;

/// The coefficient `d = 1 / (2 + sqrt(2))` of the method.
const double _d = 1 / (2 + math.sqrt2);

/// The coefficient `e32 = 6 + sqrt(2)` of the error estimate.
const double _e32 = 6 + math.sqrt2;

/// {@template rosenbrock23}
/// Implements the Rosenbrock method of order 2(3) by Shampine and Reichelt to
/// solve an initial value problem `y' = f(t, y)`, choosing the step size
/// automatically. It's meant for stiff equations, whose solutions have
/// components that change on very different time scales.
///
/// Rosenbrock methods are linearly implicit: instead of solving a nonlinear
/// system at each step (like [BackwardEuler]), they solve three linear
/// systems with the same matrix
///
/// ```none
/// W = I - h * d * J,    with    d = 1 / (2 + sqrt(2))
/// ```
///
/// where `J` is the Jacobian matrix of `f` with respect to `y` at the
/// beginning of the step. With `F_0 = f(t_n, y_n)` and `T = h * d * df/dt`,
/// each step computes
///
/// ```none
/// W * k_1 = F_0 + T
/// F_1 = f(t_n + h / 2, y_n + h * k_1 / 2)
/// W * (k_2 - k_1) = F_1 - k_1
/// y_{n+1} = y_n + h * k_2
/// F_2 = f(t_n + h, y_{n+1})
/// W * k_3 = F_2 - (6 + sqrt(2)) * (k_2 - F_1) - 2 * (k_1 - F_0) + T
/// ```
///
/// and estimates the error of `y_{n+1}` with `h * (k_1 - 2 * k_2 + k_3) / 6`.
///
///   - The solution has order 2 and the method is L-stable: it's stable with
///   any step size when the exact solution decays, and the fast components
///   that have decayed are damped instead of oscillating. The step size only
///   depends on the accuracy required on the slow components.
///
///   - The matrix `J` and the derivative `df/dt` are approximated with finite
///   differences at the beginning of each accepted step, which evaluates the
///   equations `2n + 1` times (`n` is the number of equations), and `W` is
///   factorized once per attempted step. The stages evaluate the equations
///   twice per step, and `F_2` is the first slope of the next step.
///
///   - It's the recommended method for stiff equations with low accuracy
///   (relative tolerances down to about `1e-6`). Because of its low order, it
///   needs many steps for high accuracy.
///
/// On equations that are not stiff, [DormandPrince] is much more efficient.
///
/// This is the method used by MATLAB's `ode23s`. See L. F. Shampine and M. W.
/// Reichelt, "The MATLAB ODE Suite", SIAM Journal on Scientific Computing 18
/// (1), 1997.
/// {@endtemplate}
final class Rosenbrock23 extends AdaptiveOdeSolver {
  /// {@macro rosenbrock23}
  ///
  /// {@macro adaptive_ode_solver}
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    required super.start,
    required super.end,
    super.timeVariable,
    super.relativeTolerance,
    super.absoluteTolerance,
    super.initialStepSize,
    super.maxSteps,
  });

  @override
  OdeSolution solve() {
    // The Jacobian and df/dt at the beginning of the step, which are reused
    // when the step is rejected and tried again from the same point.
    double? cachedTime;
    List<double>? cachedValues;
    late RealMatrix jacobian;
    late List<double> timeDerivative;

    AdaptiveStepResult step({
      required OdeFunction function,
      required double time,
      required List<double> values,
      required double stepSize,
      required List<double> firstSlope,
    }) {
      final n = values.length;

      if (time != cachedTime || !identical(values, cachedValues)) {
        cachedTime = time;
        cachedValues = values;
        jacobian = odeJacobian(function: function, time: time, values: values);

        final delta = stepSize.sign * _derivativeStep * math.max(time.abs(), 1);
        final shifted = function(time + delta, values);
        timeDerivative = List<double>.generate(
          n,
          (i) => (shifted[i] - firstSlope[i]) / delta,
        );
      }

      final rejected = (
        values: List<double>.filled(n, double.nan),
        error: List<double>.filled(n, double.nan),
        endSlope: null,
        denseCoefficients: null,
      );

      final hd = stepSize * _d;
      final solveLinear = shiftedJacobianSolver(
        jacobian: jacobian,
        factor: hd,
      );
      final t = List<double>.generate(n, (i) => hd * timeDerivative[i]);

      if (solveLinear == null) {
        return rejected;
      }

      // Solves W * x = b, or returns null when b is not finite (for example,
      // when the equations can't be evaluated at a stage).
      List<double>? solve(List<double> knownValues) =>
          knownValues.every((value) => value.isFinite)
          ? solveLinear(knownValues)
          : null;

      final k1 = solve(List<double>.generate(n, (i) => firstSlope[i] + t[i]));
      if (k1 == null) {
        return rejected;
      }

      final f1 = function(
        time + stepSize / 2,
        List<double>.generate(n, (i) => values[i] + stepSize * k1[i] / 2),
      );
      final k2Difference = solve(
        List<double>.generate(n, (i) => f1[i] - k1[i]),
      );
      if (k2Difference == null) {
        return rejected;
      }

      final k2 = List<double>.generate(n, (i) => k2Difference[i] + k1[i]);
      final next = List<double>.generate(
        n,
        (i) => values[i] + stepSize * k2[i],
      );
      final f2 = function(time + stepSize, next);
      final k3 = solve(
        List<double>.generate(
          n,
          (i) =>
              f2[i] -
              _e32 * (k2[i] - f1[i]) -
              2 * (k1[i] - firstSlope[i]) +
              t[i],
        ),
      );
      if (k3 == null) {
        return rejected;
      }

      return (
        values: next,
        error: List<double>.generate(
          n,
          (i) => stepSize * (k1[i] - 2 * k2[i] + k3[i]) / 6,
        ),
        endSlope: f2,
        denseCoefficients: null,
      );
    }

    return adaptiveSolveWith(this, stepper: step, order: 2, errorOrder: 2);
  }
}
