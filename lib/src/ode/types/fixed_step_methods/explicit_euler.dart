import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template explicit_euler}
/// Implements Euler's method (also known as the forward Euler method), the
/// simplest method to solve an initial value problem `y' = f(t, y)`. Each step
/// follows the slope at the beginning of the step:
///
/// ```none
/// y_{n+1} = y_n + h * f(t_n, y_n)
/// ```
///
///   - The method has order 1: doubling the number of steps only halves the
///   error, so it needs many more steps than the other methods to reach the
///   same accuracy. It's mostly useful to learn how numerical methods work, or
///   as a reference to compare them.
///
///   - The equations are evaluated once per step.
///
///   - With large steps, the solution can grow even when the exact solution
///   decays (for example, `y' = -k * y` needs `h < 2 / k`).
/// {@endtemplate}
final class ExplicitEuler extends FixedStepOdeSolver {
  /// {@macro explicit_euler}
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
      fixedStepSolve(this, stepper: ButcherTableau.euler.step);
}
