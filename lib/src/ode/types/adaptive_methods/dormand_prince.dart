import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template dormand_prince}
/// Implements the Dormand-Prince method to solve an initial value problem
/// `y' = f(t, y)`, choosing the step size automatically. It's an embedded pair
/// of explicit Runge-Kutta methods of orders 5 and 4, with seven slopes.
///
///   - The integration continues with the fifth-order solution, while the
///   fourth-order solution is only used to estimate the error.
///
///   - The last slope is evaluated at the end of the step, so it's the first
///   slope of the next step: the equations are evaluated six times per step
///   (plus the rejected steps).
///
///   - It's the recommended method for non-stiff equations, especially for
///   medium and high accuracy (relative tolerances between about `1e-5` and
///   `1e-12`).
///
/// This is the method used by MATLAB's `ode45` and by the `RK45` method of
/// SciPy (the default of `solve_ivp`). See J. R. Dormand and P. J. Prince,
/// "A family of embedded Runge-Kutta formulae", Journal of Computational and
/// Applied Mathematics 6 (1), 1980.
/// {@endtemplate}
final class DormandPrince extends AdaptiveOdeSolver {
  /// {@macro dormand_prince}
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
  OdeSolution solve() =>
      adaptiveSolve(this, pair: EmbeddedButcherTableau.dormandPrince);
}
