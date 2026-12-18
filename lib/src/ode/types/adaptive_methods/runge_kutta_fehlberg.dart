import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';

/// {@template runge_kutta_fehlberg}
/// Implements the Runge-Kutta-Fehlberg method (often called RKF45) to solve
/// an initial value problem `y' = f(t, y)`, choosing the step size
/// automatically. It's an embedded pair of explicit Runge-Kutta methods of
/// orders 4 and 5, which share six slopes.
///
///   - As in Fehlberg's original method, the integration continues with the
///   fourth-order solution, while the fifth-order solution is only used to
///   estimate the error.
///
///   - The equations are evaluated six times per step (plus the rejected
///   steps).
///
///   - It was one of the first methods with an automatic step size, and it's
///   still widely taught. However, [DormandPrince] is usually more accurate
///   with the same number of evaluations, because it continues with the
///   fifth-order solution and its coefficients were chosen to minimize the
///   error of that solution.
///
/// See E. Fehlberg, "Low-order classical Runge-Kutta formulas with stepsize
/// control and their application to some heat transfer problems", NASA
/// Technical Report R-315, 1969.
/// {@endtemplate}
final class RungeKuttaFehlberg extends AdaptiveOdeSolver {
  /// {@macro runge_kutta_fehlberg}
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
      adaptiveSolve(this, pair: EmbeddedButcherTableau.rungeKuttaFehlberg);
}
