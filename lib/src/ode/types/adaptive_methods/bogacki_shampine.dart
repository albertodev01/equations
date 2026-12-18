import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template bogacki_shampine}
/// Implements the Bogacki-Shampine method to solve an initial value problem
/// `y' = f(t, y)`, choosing the step size automatically. It's an embedded pair
/// of explicit Runge-Kutta methods of orders 3 and 2:
///
/// ```none
/// k_1 = f(t_n, y_n)
/// k_2 = f(t_n + h / 2, y_n + h * k_1 / 2)
/// k_3 = f(t_n + 3h / 4, y_n + 3h * k_2 / 4)
///
/// y_{n+1} = y_n + h * (2 * k_1 + 3 * k_2 + 4 * k_3) / 9
///
/// k_4 = f(t_n + h, y_{n+1})
/// z_{n+1} = y_n + h * (7 * k_1 / 24 + k_2 / 4 + k_3 / 3 + k_4 / 8)
/// ```
///
///   - The integration continues with the third-order solution `y_{n+1}`,
///   while the second-order solution `z_{n+1}` is only used to estimate the
///   error.
///
///   - The last slope `k_4` is the first slope of the next step, so the
///   equations are evaluated three times per step (plus the rejected steps).
///
///   - It's efficient for low accuracy (relative tolerances between about
///   `1e-3` and `1e-6`). For higher accuracy, [DormandPrince] needs fewer
///   steps.
///
/// This is the method used by MATLAB's `ode23` and by the `RK23` method of
/// SciPy. See P. Bogacki and L. F. Shampine, "A 3(2) pair of Runge-Kutta
/// formulas", Applied Mathematics Letters 2 (4), 1989.
/// {@endtemplate}
final class BogackiShampine extends AdaptiveOdeSolver {
  /// {@macro bogacki_shampine}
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
      adaptiveSolve(this, pair: EmbeddedButcherTableau.bogackiShampine);
}
