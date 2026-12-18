import 'package:equations/equations.dart';

/// {@template fixed_step_ode_solver}
/// This class is extended by the [OdeSolver] types that divide the interval
/// from [start] to [end] into [steps] steps of the same size
///
/// ```none
/// h = (end - start) / steps
/// ```
///
/// and compute the solution at `t_n = start + n * h`, for
/// `n = 0, 1, ..., steps`. The returned [OdeSolution] has `steps + 1` times,
/// the first one is [start] and the last one is exactly [end]. An explicit
/// method with `s` stages evaluates the equations `s * steps + 1` times: the
/// derivative at each time is also the first stage of the next step, and it
/// is evaluated once more at [end].
///
/// The error of a method of order `p` is proportional to `h^p`, so doubling
/// the number of steps divides it by about `2^p`. The accuracy depends on the
/// number of steps chosen by the user, because the step size is never changed:
/// when the solution changes quickly on a small part of the interval, the
/// whole interval needs small steps.
///
/// There are currently five subclasses of [FixedStepOdeSolver]:
///
///  - [ExplicitEuler], of order 1;
///  - [Heun], of order 2;
///  - [MidpointMethod], of order 2;
///  - [RungeKutta4], of order 4;
///  - [BackwardEuler], of order 1, which is implicit and meant for stiff
///    equations.
///
/// The [solve] method throws an [OdeException] if the solution becomes NaN or
/// infinite, which happens when the equations have a singularity (for
/// example, the solution of `y' = y^2` with `y(0) = 1` is `1 / (1 - t)`) or
/// when they're not defined on the whole interval.
/// {@endtemplate}
abstract base class FixedStepOdeSolver extends OdeSolver {
  /// {@macro fixed_step_ode_solver}
  ///
  /// {@macro ode_solver}
  ///
  /// The [steps] parameter is the number of steps made from [start] to [end].
  /// By default, it is `100`.
  ///
  /// Also throws an [OdeException] if [steps] is not positive.
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    required super.start,
    required super.end,
    super.timeVariable,
    this.steps = 100,
  }) {
    if (steps <= 0) {
      throw const OdeException('The number of steps must be positive.');
    }
  }

  /// The number of steps of the same size made from [start] to [end].
  final int steps;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is FixedStepOdeSolver) {
      return super == other && steps == other.steps;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(super.hashCode, steps);
}
