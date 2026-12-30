import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';
import 'package:equations/src/ode/ode_solution.dart';

/// The largest number of times the Newton step is halved when it doesn't
/// reduce the residual.
const _maxHalvings = 10;

/// {@template shooting_method}
/// Implements the shooting method to solve a boundary value problem
/// `y' = f(t, y)`. The values at [start] that are not given by
/// [startValues] are unknown: the method guesses them, solves the initial
/// value problem from [start] to [end], and compares the values at [end] with
/// [endValues]. The differences
///
/// ```none
/// r_i(s) = y_i(end; s) - endValues[i]
/// ```
///
/// for each variable `y_i` with a known end value, are a system of nonlinear
/// equations in the unknown start values `s`, which is solved with Newton's
/// method:
///
///  - the Jacobian matrix of `r` is approximated with forward differences:
///    each column solves another initial value problem, where a single
///    unknown start value is changed by `sqrt(relativeTolerance) * max(|s_j|,
///    1)`;
///  - when the Newton step doesn't reduce the largest residual, it's halved up
///    to 10 times, which makes the method more robust when the initial guess
///    is far from the solution;
///  - the iterations stop when every residual satisfies
///    `|r_i| <= tolerance * (1 + |endValues[i]|)`. The method never returns
///    a solution whose residuals are larger than that.
///
/// For a linear problem (whose equations are linear in the variables), the
/// residuals are linear in `s` and the method converges in one iteration.
///
/// The initial value problems are solved by [DormandPrince] with the given
/// tolerances, or by [Rosenbrock23] when [stiff] is `true`. The accuracy of
/// the solution depends on these tolerances, which should be smaller than
/// [tolerance].
///
/// ## Limitations
///
/// The shooting method works well on short intervals. When the equations have
/// solutions that grow very quickly (such as `exp(50 * t)`), a small change
/// of the start values causes a huge change of the end values: the residuals
/// can't be computed accurately, and [solve] throws an [OdeException] because
/// it can't reduce them below [tolerance] (or the initial value problem may
/// overflow).
///
/// A nonlinear problem may have more than one solution. If the method
/// converges, it finds one of them, which depends on [initialGuess] and is
/// usually (but not always) the closest one.
/// {@endtemplate}
final class ShootingMethod extends BvpSolver {
  /// {@macro bvp_solver}
  ///
  /// {@macro shooting_method}
  ///
  /// Parameters:
  ///   - [initialGuess] contains a guess for each unknown start value (the
  ///     `null` values of [startValues]), in the same order. When it's
  ///     `null`, the guess of an unknown start value is the end value of the
  ///     same variable, if it's known, or `0` otherwise;
  ///   - [stiff] chooses [Rosenbrock23] (when `true`) or [DormandPrince] (when
  ///     `false`, the default) to solve the initial value problems;
  ///   - [relativeTolerance] (by default `1.0e-8`), [absoluteTolerance] (by
  ///     default `1.0e-10`) and [maxSteps] (by default `10000`) are the
  ///     parameters of the [AdaptiveOdeSolver] that solves the initial value
  ///     problems;
  ///   - [tolerance] (by default `1.0e-6`) is the accuracy required on the
  ///     boundary conditions;
  ///   - [maxIterations] (by default `50`) is the maximum number of
  ///     iterations of Newton's method.
  ///
  /// Also throws an [OdeException] if:
  ///   - [initialGuess] is not `null` and its length is different from the
  ///     number of unknown start values, or it contains NaN or infinite
  ///     values, or
  ///   - [relativeTolerance], [absoluteTolerance] or [tolerance] is not
  ///     positive, or it is NaN or infinite, or
  ///   - [maxSteps] or [maxIterations] is not positive.
  new({
    required super.equations,
    required super.variables,
    required super.startValues,
    required super.endValues,
    required super.start,
    required super.end,
    super.timeVariable,
    List<double>? initialGuess,
    this.stiff = false,
    this.relativeTolerance = 1.0e-8,
    this.absoluteTolerance = 1.0e-10,
    this.maxSteps = 10000,
    this.tolerance = 1.0e-6,
    this.maxIterations = 50,
  }) : initialGuess = initialGuess == null
           ? null
           : List.unmodifiable(initialGuess) {
    final unknowns = startValues.where((value) => value == null).length;

    if (initialGuess case final guess?) {
      if (guess.length != unknowns) {
        throw OdeException(
          'There must be $unknowns values in the initial guess (one for each '
          'unknown start value) but there are ${guess.length}.',
        );
      }

      if (!guess.every((value) => value.isFinite)) {
        throw const OdeException(
          'The initial guess must contain only finite values.',
        );
      }
    }

    for (final (name, value) in [
      ('relative tolerance', relativeTolerance),
      ('absolute tolerance', absoluteTolerance),
      ('tolerance', tolerance),
    ]) {
      if (!value.isFinite || value <= 0) {
        throw OdeException('The $name must be a positive, finite value.');
      }
    }

    if (maxSteps <= 0) {
      throw const OdeException(
        'The maximum number of steps must be positive.',
      );
    }

    if (maxIterations <= 0) {
      throw const OdeException(
        'The maximum number of iterations must be positive.',
      );
    }
  }

  /// A guess for each unknown start value, in the same order as
  /// [startValues], or `null` to use the default guess. This list cannot be
  /// modified.
  final List<double>? initialGuess;

  /// Whether the initial value problems are solved by [Rosenbrock23] (when
  /// `true`) or by [DormandPrince] (when `false`).
  final bool stiff;

  /// The relative tolerance of the [AdaptiveOdeSolver] that solves the
  /// initial value problems.
  final double relativeTolerance;

  /// The absolute tolerance of the [AdaptiveOdeSolver] that solves the
  /// initial value problems.
  final double absoluteTolerance;

  /// The maximum number of steps of the [AdaptiveOdeSolver] that solves the
  /// initial value problems.
  final int maxSteps;

  /// The accuracy required on the boundary conditions at [end].
  final double tolerance;

  /// The maximum number of iterations of Newton's method.
  final int maxIterations;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is ShootingMethod) {
      final guess = initialGuess;
      final otherGuess = other.initialGuess;

      return super == other &&
          (guess == null || otherGuess == null
              ? guess == otherGuess
              : NonLinearSystemUtils.sameItems(guess, otherGuess)) &&
          stiff == other.stiff &&
          relativeTolerance == other.relativeTolerance &&
          absoluteTolerance == other.absoluteTolerance &&
          maxSteps == other.maxSteps &&
          tolerance == other.tolerance &&
          maxIterations == other.maxIterations;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    initialGuess == null ? null : Object.hashAll(initialGuess!),
    stiff,
    relativeTolerance,
    absoluteTolerance,
    maxSteps,
    tolerance,
    maxIterations,
  );

  /// {@macro shooting_method}
  ///
  /// The [OdeSolution.evaluations] of the returned solution counts the
  /// evaluations of all the initial value problems solved by the method, not
  /// only the last one.
  ///
  /// Throws an [OdeException] if:
  ///   - the initial value problem can't be solved with the initial guess
  ///     (for example, because its solution has a singularity), or while
  ///     approximating the Jacobian matrix, or
  ///   - the Jacobian matrix of the residuals is singular, which happens when
  ///     the boundary value problem has no solution or infinitely many
  ///     solutions near the current guess, or
  ///   - Newton's method doesn't converge within [maxIterations] iterations,
  ///     or the Newton step (halved up to 10 times) can't reduce the
  ///     residuals, which happens when the problem is ill-conditioned or when
  ///     [tolerance] can't be reached with the accuracy of the initial value
  ///     problems.
  @override
  OdeSolution solve() {
    final unknowns = Iterable<int>.generate(
      variables.length,
    ).where((i) => startValues[i] == null).toList();
    final conditions = Iterable<int>.generate(
      variables.length,
    ).where((i) => endValues[i] != null).toList();
    final scales = conditions.map((i) => 1 + endValues[i]!.abs()).toList();

    var evaluations = 0;

    // Solves the initial value problem with the unknown start values equal to
    // the given guess, and returns its solution and the residuals.
    ({OdeSolution solution, List<double> residuals}) shoot(
      List<double> guess,
    ) {
      var next = 0;
      final initialValues = startValues
          .map((value) => value ?? guess[next++])
          .toList();
      final solution = _initialValueProblem(initialValues).solve();
      evaluations += solution.evaluations;
      final last = solution.values.last;

      return (
        solution: solution,
        residuals: conditions.map((i) => last[i] - endValues[i]!).toList(),
      );
    }

    // The largest residual, relative to the scale of its condition.
    double norm(List<double> residuals) =>
        Iterable<int>.generate(
          residuals.length,
        ).fold(
          0,
          (largest, i) => math.max(largest, residuals[i].abs() / scales[i]),
        );

    var guess = List<double>.of(
      initialGuess ?? unknowns.map((i) => endValues[i] ?? 0),
    );

    ({OdeSolution solution, List<double> residuals}) current;
    try {
      current = shoot(guess);
    } on OdeException catch (exception) {
      throw OdeException(
        "The initial value problem couldn't be solved with the initial guess "
        '$guess: ${exception.message}',
      );
    }

    for (var iteration = 0; iteration < maxIterations; ++iteration) {
      final residualNorm = norm(current.residuals);

      if (residualNorm <= tolerance) {
        return withEvaluations(current.solution, evaluations);
      }

      final step = _newtonStep(
        guess: guess,
        residuals: current.residuals,
        endValues: conditions.map((i) => current.solution.values.last[i]),
        shoot: (guess) => shoot(guess).residuals,
      );

      // Halves the step until it reduces the residuals.
      var factor = 1.0;
      ({OdeSolution solution, List<double> residuals})? next;
      for (var i = 0; i <= _maxHalvings && next == null; ++i, factor /= 2) {
        final candidate = List<double>.generate(
          guess.length,
          (j) => guess[j] + factor * step[j],
        );

        try {
          final result = shoot(candidate);
          if (norm(result.residuals) < residualNorm) {
            next = result;
            guess = candidate;
          }
        } on OdeException {
          // The initial value problem can't be solved with this guess, so the
          // step is too long.
        }
      }

      if (next == null) {
        throw OdeException(
          "Newton's method couldn't reduce the residuals of the boundary "
          'conditions (${current.residuals}) with the start values $guess. '
          'The problem may be ill-conditioned (for example, when its '
          'solutions grow very quickly), or the tolerance may be smaller than '
          'the accuracy of the initial value problems. Try with a different '
          'initial guess, a larger tolerance, or smaller tolerances of the '
          'initial value problems.',
        );
      }

      current = next;
    }

    if (norm(current.residuals) <= tolerance) {
      return withEvaluations(current.solution, evaluations);
    }

    throw OdeException(
      "Newton's method didn't converge in $maxIterations iterations: the "
      'residuals of the boundary conditions are ${current.residuals} with the '
      'start values $guess. Try with a different initial guess, or with more '
      'iterations.',
    );
  }

  /// Returns the solver of the initial value problem with the given
  /// [initialValues].
  AdaptiveOdeSolver _initialValueProblem(List<double> initialValues) => stiff
      ? Rosenbrock23(
          equations: equations,
          variables: variables,
          initialValues: initialValues,
          start: start,
          end: end,
          timeVariable: timeVariable,
          relativeTolerance: relativeTolerance,
          absoluteTolerance: absoluteTolerance,
          maxSteps: maxSteps,
        )
      : DormandPrince(
          equations: equations,
          variables: variables,
          initialValues: initialValues,
          start: start,
          end: end,
          timeVariable: timeVariable,
          relativeTolerance: relativeTolerance,
          absoluteTolerance: absoluteTolerance,
          maxSteps: maxSteps,
        );

  /// Returns the Newton step `d` that solves `J * d = -r`, where `r` is
  /// [residuals] at [guess] and `J` is the Jacobian matrix of the residuals,
  /// approximated with forward differences by calling [shoot]. The
  /// [endValues] are the values at [end] of the variables with a boundary
  /// condition there, which determine the accuracy of the residuals.
  List<double> _newtonStep({
    required List<double> guess,
    required List<double> residuals,
    required Iterable<double> endValues,
    required List<double> Function(List<double> guess) shoot,
  }) {
    final n = guess.length;
    final increment = math.sqrt(relativeTolerance);
    final accuracy =
        100 *
        (absoluteTolerance +
            relativeTolerance *
                endValues.fold(1.0, (largest, value) {
                  return math.max(largest, value.abs());
                }));
    final singular = OdeException(
      'The Jacobian matrix of the boundary conditions is singular at the '
      'start values $guess: the problem may have no solution, or infinitely '
      'many solutions.',
    );

    // When the values at the end are large, a small increment can be hidden by
    // the errors of the initial value problems: a larger one is tried before
    // concluding that the matrix is singular.
    final largestEnd = endValues.fold<double>(
      1,
      (largest, value) => math.max(largest, value.abs()),
    );

    List<double> column(int j, double size) {
      final shifted = List<double>.of(guess);
      shifted[j] += increment * math.max(guess[j].abs(), size);
      final delta = shifted[j] - guess[j];

      final List<double> shiftedResiduals;
      try {
        shiftedResiduals = shoot(shifted);
      } on OdeException catch (exception) {
        throw OdeException(
          "The initial value problem couldn't be solved with the start values "
          '$shifted, while approximating the Jacobian matrix: '
          '${exception.message}',
        );
      }

      final changes = List<double>.generate(
        n,
        (i) => shiftedResiduals[i] - residuals[i],
      );

      if (changes.every((change) => !(change.abs() > accuracy))) {
        if (size < largestEnd) {
          return column(j, largestEnd);
        }
        throw singular;
      }

      return changes.map((change) => change / delta).toList();
    }

    final columns = List<List<double>>.generate(n, (j) => column(j, 1));

    final jacobian = RealMatrix.fromFlattenedData(
      rows: n,
      columns: n,
      data: List<double>.generate(
        n * n,
        (index) => columns[index % n][index ~/ n],
      ),
    );

    try {
      return LUSolver(
        matrix: jacobian,
        knownValues: residuals.map((value) => -value).toList(),
      ).solve();
    } on SystemSolverException {
      throw singular;
    }
  }
}
