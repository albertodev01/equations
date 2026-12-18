import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template midpoint_method}
/// Implements the explicit midpoint method (also known as the modified Euler
/// method) to solve an initial value problem `y' = f(t, y)`. Each step makes
/// an Euler step to the middle of the step and then follows the slope there:
///
/// ```none
/// k_1 = f(t_n, y_n)
/// k_2 = f(t_n + h / 2, y_n + h * k_1 / 2)
///
/// y_{n+1} = y_n + h * k_2
/// ```
///
///   - The method has order 2: doubling the number of steps divides the error
///   by about 4.
///
///   - The equations are evaluated twice per step.
///
/// This is not the same as [MidpointRule], which computes integrals.
/// {@endtemplate}
final class MidpointMethod extends FixedStepOdeSolver {
  /// {@macro midpoint_method}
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
      fixedStepSolve(this, stepper: ButcherTableau.midpoint.step);
}
