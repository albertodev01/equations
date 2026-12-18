import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template runge_kutta4}
/// Implements the classic fourth-order Runge-Kutta method (often called RK4)
/// to solve an initial value problem `y' = f(t, y)`. Each step combines four
/// slopes, at the beginning, twice in the middle and at the end of the step:
///
/// ```none
/// k_1 = f(t_n, y_n)
/// k_2 = f(t_n + h / 2, y_n + h * k_1 / 2)
/// k_3 = f(t_n + h / 2, y_n + h * k_2 / 2)
/// k_4 = f(t_n + h, y_n + h * k_3)
///
/// y_{n+1} = y_n + h * (k_1 + 2 * k_2 + 2 * k_3 + k_4) / 6
/// ```
///
///   - The method has order 4: doubling the number of steps divides the error
///   by about 16. It's the most common choice when the solution is smooth and
///   the step size is known in advance.
///
///   - The equations are evaluated four times per step.
///
///   - When the equations only depend on `t`, the method is equal to
///   Simpson's rule, so it's exact when `y'` is a polynomial of degree 3 or
///   lower.
/// {@endtemplate}
final class RungeKutta4 extends FixedStepOdeSolver {
  /// {@macro runge_kutta4}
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
      fixedStepSolve(this, stepper: ButcherTableau.rungeKutta4.step);
}
