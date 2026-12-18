import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template heun}
/// Implements Heun's method (also known as the improved Euler method or the
/// explicit trapezoidal rule) to solve an initial value problem
/// `y' = f(t, y)`. Each step makes an Euler step to predict the end point and
/// then follows the average of the slopes at the two ends:
///
/// ```none
/// k_1 = f(t_n, y_n)
/// k_2 = f(t_n + h, y_n + h * k_1)
///
/// y_{n+1} = y_n + h * (k_1 + k_2) / 2
/// ```
///
///   - The method has order 2: doubling the number of steps divides the error
///   by about 4.
///
///   - The equations are evaluated twice per step.
/// {@endtemplate}
final class Heun extends FixedStepOdeSolver {
  /// {@macro heun}
  ///
  /// {@macro fixed_step_ode_solver}
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    required super.start,
    required super.end,
    super.timeVariable,
    super.steps,
  });

  @override
  OdeSolution solve() =>
      fixedStepSolve(this, stepper: ButcherTableau.heun.step);
}
