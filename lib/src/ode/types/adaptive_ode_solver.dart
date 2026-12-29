import 'package:equations/equations.dart';

/// {@template adaptive_ode_solver}
/// This class is extended by the [OdeSolver] types that choose the size of
/// each step automatically, so that the error made on each step is about the
/// required tolerance. Each step computes two solutions of different orders,
/// whose difference estimates the error of the step without evaluating the
/// equations again:
///
///  - when the error is small enough, the step is accepted and the next step
///    is longer if the error was much smaller than required;
///  - otherwise, the step is rejected and tried again with a shorter step.
///
/// As a consequence, the steps are short where the solution changes quickly
/// and long where it is smooth, and the times of the returned [OdeSolution]
/// are not equally spaced. The first time is [start] and the last one is
/// exactly [end]. Use [OdeSolution.evaluateAt] to get the solution at any
/// other time.
///
/// The estimated error of each variable `y_i` is divided by
///
/// ```none
/// absoluteTolerance + relativeTolerance * |y_i|
/// ```
///
/// where `|y_i|` is the largest of the values at the two ends of the step. The
/// step is accepted when the root mean square of these ratios is at most 1, so
/// with two or more variables a single one can exceed its tolerance. The
/// [relativeTolerance] controls the number of correct digits, while the
/// [absoluteTolerance] matters when a variable is close to zero. The tolerances
/// control the error of each step rather than the error at the end, which is
/// usually larger but proportional to them. Smaller tolerances give a more
/// accurate solution with more steps:
///
/// ```dart
/// import 'dart:math' as math;
///
/// // y' = -2 * t * y with y(0) = 1, whose solution is exp(-t^2)
/// final solution = DormandPrince(
///   equations: ['-2*t*y'],
///   variables: ['y'],
///   initialValues: [1],
///   start: 0,
///   end: 2,
///   relativeTolerance: 1e-10,
///   absoluteTolerance: 1e-12,
/// ).solve();
///
/// // About 2e-12 (it's about 2e-8 with the default tolerances)
/// print((solution.values.last.first - math.exp(-4)).abs());
/// print(solution.times.length); // 109 (it's 23 with the default tolerances)
/// ```
///
/// There are currently four subclasses of [AdaptiveOdeSolver]:
///
///  - [BogackiShampine], of order 3, for low accuracy;
///  - [RungeKuttaFehlberg], of order 4;
///  - [DormandPrince], of order 5, which is the recommended default;
///  - [Rosenbrock23], of order 2, which is linearly implicit and meant for
///    stiff equations.
///
/// The [solve] method throws an [OdeException] if:
///   - the equations can't be evaluated at the initial values, or
///   - the step size becomes too small compared with the time, which happens
///     when the solution has a singularity (for example, the solution of
///     `y' = y^2` with `y(0) = 1` is `1 / (1 - t)`), when the equations are
///     not defined on the whole interval, or when the tolerances are too
///     small to be reached with the precision of a [double], or
///   - the number of attempted steps (accepted or rejected) reaches
///     [maxSteps] before [end], which happens when the equations are stiff (use
///     [Rosenbrock23] for them) or when the interval is very long compared
///     with the scale of the solution.
/// {@endtemplate}
abstract base class AdaptiveOdeSolver extends OdeSolver {
  /// {@macro adaptive_ode_solver}
  ///
  /// {@macro ode_solver}
  ///
  /// Parameters:
  ///   - [relativeTolerance] is the relative accuracy required on each step;
  ///   - [absoluteTolerance] is the absolute accuracy required on each step;
  ///   - [initialStepSize] is the size of the first step that is tried. When
  ///     it is `null`, it's estimated from the equations at [start];
  ///   - [maxSteps] is the maximum number of steps, accepted or rejected.
  ///
  /// Also throws an [OdeException] if [relativeTolerance] or
  /// [absoluteTolerance] is not positive, or if it is NaN or infinite, if
  /// [initialStepSize] is not null and it is not positive or not finite, or
  /// if [maxSteps] is not positive.
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    required super.start,
    required super.end,
    super.timeVariable,
    this.relativeTolerance = 1.0e-6,
    this.absoluteTolerance = 1.0e-9,
    this.initialStepSize,
    this.maxSteps = 10000,
  }) {
    if (!relativeTolerance.isFinite || relativeTolerance <= 0) {
      throw const OdeException(
        'The relative tolerance must be a positive, finite value.',
      );
    }

    if (!absoluteTolerance.isFinite || absoluteTolerance <= 0) {
      throw const OdeException(
        'The absolute tolerance must be a positive, finite value.',
      );
    }

    if (initialStepSize case final size? when !size.isFinite || size <= 0) {
      throw const OdeException(
        'The initial step size must be a positive, finite value.',
      );
    }

    if (maxSteps <= 0) {
      throw const OdeException(
        'The maximum number of steps must be positive.',
      );
    }
  }

  /// The relative accuracy required on each step.
  final double relativeTolerance;

  /// The absolute accuracy required on each step, which matters when a
  /// variable is close to zero.
  final double absoluteTolerance;

  /// The size of the first step that is tried, or `null` when it is estimated
  /// from the equations at [start]. It's always positive, even when [end] is
  /// smaller than [start].
  final double? initialStepSize;

  /// The maximum number of steps, accepted or rejected.
  final int maxSteps;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is AdaptiveOdeSolver) {
      return super == other &&
          relativeTolerance == other.relativeTolerance &&
          absoluteTolerance == other.absoluteTolerance &&
          initialStepSize == other.initialStepSize &&
          maxSteps == other.maxSteps;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    relativeTolerance,
    absoluteTolerance,
    initialStepSize,
    maxSteps,
  );
}
