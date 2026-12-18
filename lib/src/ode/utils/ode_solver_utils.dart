import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/ode/ode_solution.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';

/// The machine epsilon (2^-52), the distance between 1 and the next double.
const _epsilon = 2.220446049250313e-16;

/// The step size is multiplied by this value, which is smaller than 1, to
/// make it more likely that the next step is accepted.
const _safetyFactor = 0.9;

/// The smallest factor by which the step size is multiplied after a step.
const _minimumFactor = 0.2;

/// The largest factor by which the step size is multiplied after a step.
const _maximumFactor = 5.0;

/// Makes a step of a fixed-step method: given the right-hand side [function],
/// the current [time] and [values], the [stepSize] and the [firstSlope]
/// `f(time, values)`, it returns the values at `time + stepSize`.
typedef OdeStepper = List<double> Function({
  required OdeFunction function,
  required double time,
  required List<double> values,
  required double stepSize,
  required List<double> firstSlope,
});

/// Solves the given [solver] by making [FixedStepOdeSolver.steps] steps with
/// [stepper].
///
/// The times are `start + n * h`, where `h = (end - start) / steps`, except
/// for the last one which is exactly `end`. Each step goes from one time to
/// the next one, so the step size is `h` up to rounding errors.
///
/// The derivatives are evaluated once at each time, and the derivative at the
/// start of a step is passed to [stepper] as its first slope. The number of
/// evaluations counts these `steps + 1` evaluations and every call to
/// [OdeSolver.evaluateOn] made by [stepper].
///
/// Throws an [OdeException] if the values computed by a step are NaN or
/// infinite.
OdeSolution fixedStepSolve(
  FixedStepOdeSolver solver, {
  required OdeStepper stepper,
}) {
  var evaluations = 0;
  List<double> function(double time, List<double> values) {
    evaluations++;
    return solver.evaluateOn(time, values);
  }

  final steps = solver.steps;
  final stepSize = (solver.end - solver.start) / steps;
  final times = List<double>.generate(
    steps + 1,
    (n) => n == steps ? solver.end : solver.start + n * stepSize,
  );
  final values = [List<double>.of(solver.initialValues)];
  final derivatives = [function(times.first, values.first)];

  for (var n = 0; n < steps; ++n) {
    final next = stepper(
      function: function,
      time: times[n],
      values: values[n],
      stepSize: times[n + 1] - times[n],
      firstSlope: derivatives[n],
    );

    if (!next.every((value) => value.isFinite)) {
      throw OdeException(
        'The solution at ${solver.timeVariable} = ${times[n + 1]} is not '
        'finite: $next. The equations may have a singularity, or they may '
        'not be defined, near ${solver.timeVariable} = ${times[n]}. If the '
        'solution is smooth, try with more steps.',
      );
    }

    values.add(next);
    derivatives.add(function(times[n + 1], next));
  }

  return OdeSolution(
    times: times,
    values: values,
    derivatives: derivatives,
    evaluations: evaluations,
  );
}

/// Returns the root mean square of `error_i / scale_i`, where
/// `scale_i = absoluteTolerance + relativeTolerance * max(|y_i|, |z_i|)`, `y`
/// is [values] and `z` is [nextValues]. A step whose [error] has a norm
/// smaller than or equal to 1 satisfies the tolerances.
///
/// The result is NaN when any of the values is NaN.
double scaledErrorNorm({
  required List<double> error,
  required List<double> values,
  required List<double> nextValues,
  required double relativeTolerance,
  required double absoluteTolerance,
}) {
  var sum = 0.0;
  for (var i = 0; i < error.length; ++i) {
    final scale =
        absoluteTolerance +
        relativeTolerance * math.max(values[i].abs(), nextValues[i].abs());
    final ratio = error[i] / scale;
    sum += ratio * ratio;
  }

  return math.sqrt(sum / error.length);
}

/// Estimates the size of the first step of a method of the given [order],
/// starting from [values] at [time], where [slope] is `f(time, values)`. The
/// step goes towards [direction], which is `1` or `-1`, and the returned size
/// is positive and never larger than [maximumStepSize].
///
/// This is the algorithm described by Hairer, Norsett and Wanner in "Solving
/// Ordinary Differential Equations I", section II.4. It makes an Euler step
/// of size `h0 = 0.01 * ||y|| / ||f||` to estimate the second derivative `y''`
/// and then chooses `h` such that `h^(order + 1) * max(||f||, ||y''||)` is
/// about `0.01`, where the norms are scaled by the tolerances. The function
/// is evaluated once.
double initialStepSize({
  required OdeFunction function,
  required double time,
  required List<double> values,
  required List<double> slope,
  required double direction,
  required int order,
  required double relativeTolerance,
  required double absoluteTolerance,
  required double maximumStepSize,
}) {
  final scales = values
      .map((value) => absoluteTolerance + relativeTolerance * value.abs())
      .toList();
  double norm(List<double> vector) => math.sqrt(
    Iterable<int>.generate(vector.length).fold<double>(0, (sum, i) {
          final ratio = vector[i] / scales[i];
          return sum + ratio * ratio;
        }) /
        vector.length,
  );

  final valuesNorm = norm(values);
  final slopeNorm = norm(slope);
  final firstGuess = math.min(
    valuesNorm < 1.0e-5 || slopeNorm < 1.0e-5
        ? 1.0e-6
        : 0.01 * valuesNorm / slopeNorm,
    maximumStepSize,
  );

  final eulerStep = List<double>.generate(
    values.length,
    (i) => values[i] + direction * firstGuess * slope[i],
  );
  final nextSlope = function(time + direction * firstGuess, eulerStep);
  final secondDerivativeNorm =
      norm(
        List<double>.generate(slope.length, (i) => nextSlope[i] - slope[i]),
      ) /
      firstGuess;

  final derivativesNorm = math.max(slopeNorm, secondDerivativeNorm);
  final secondGuess = derivativesNorm <= 1.0e-15
      ? math.max(1.0e-6, firstGuess * 1.0e-3)
      : math.pow(0.01 / derivativesNorm, 1 / (order + 1)).toDouble();

  final stepSize = math.min(
    math.min(100 * firstGuess, secondGuess),
    maximumStepSize,
  );

  // The function may not be finite after the Euler step, which makes the
  // estimate NaN: the first guess is used instead.
  return stepSize.isFinite ? stepSize : firstGuess;
}

/// Solves the given [solver] with the embedded Runge-Kutta [pair], choosing
/// the size of each step so that the error estimate of the pair satisfies
/// the tolerances of [solver].
///
/// After each step, the step size is multiplied by
///
/// ```none
/// 0.9 * err^(-1 / (q + 1))
/// ```
///
/// where `err` is the [scaledErrorNorm] of the error estimate and `q` is the
/// [EmbeddedButcherTableau.errorOrder]. The factor is kept between 0.2 and 5,
/// and it's never larger than 1 right after a rejected step. A step is
/// rejected when `err > 1` or when the new values are not finite. The step is
/// shortened so that the last one ends exactly at [OdeSolver.end], and it's
/// extended by up to 1% to avoid a last step that is much shorter than the
/// previous ones.
///
/// The slope at the end of each accepted step is the derivative of the
/// solution at that time, and it is also the first slope of the next step.
/// When the pair is "first same as last", it is the last slope of the step,
/// so it costs no evaluation.
///
/// When the pair has a [EmbeddedButcherTableau.denseOutput], the returned
/// solution is interpolated with it (see [denseOdeSolution]). Otherwise, it
/// uses cubic Hermite interpolation.
///
/// Throws an [OdeException] if the equations can't be evaluated at the
/// initial values, if the step size becomes smaller than
/// `16 * epsilon * max(|t|, |end - start|)`, or if the number of attempted
/// steps reaches [AdaptiveOdeSolver.maxSteps].
OdeSolution adaptiveSolve(
  AdaptiveOdeSolver solver, {
  required EmbeddedButcherTableau pair,
}) {
  var evaluations = 0;
  List<double> function(double time, List<double> values) {
    evaluations++;
    return solver.evaluateOn(time, values);
  }

  final tableau = pair.tableau;
  final interval = solver.end - solver.start;
  final direction = interval.sign;
  final exponent = -1 / (pair.errorOrder + 1);
  final timeVariable = solver.timeVariable;

  var time = solver.start;
  var values = List<double>.of(solver.initialValues);
  var slope = function(time, values);

  if (!slope.every((value) => value.isFinite)) {
    throw OdeException(
      "Couldn't evaluate the equations at $timeVariable = $time with the "
      'initial values $values. The derivatives are $slope.',
    );
  }

  final times = [time];
  final trajectory = [values];
  final derivatives = [slope];
  final denseOutput = <List<List<double>>>[];
  var stepSize =
      solver.initialStepSize ??
      initialStepSize(
        function: function,
        time: time,
        values: values,
        slope: slope,
        direction: direction,
        order: pair.order,
        relativeTolerance: solver.relativeTolerance,
        absoluteTolerance: solver.absoluteTolerance,
        maximumStepSize: interval.abs(),
      );
  var attempts = 0;
  var rejected = false;

  while (time != solver.end) {
    if (attempts >= solver.maxSteps) {
      throw OdeException(
        'The maximum number of steps (${solver.maxSteps}) has been reached '
        'at $timeVariable = $time, before the end (${solver.end}). The '
        'equations may be stiff, or the tolerances may be too small. Try '
        'with a larger maximum number of steps.',
      );
    }

    if (stepSize < 16 * _epsilon * math.max(time.abs(), interval.abs())) {
      throw OdeException(
        'The step size became too small at $timeVariable = $time, with the '
        'values $values. The solution may have a singularity there, the '
        'equations may not be defined after it, or the tolerances may be too '
        'small.',
      );
    }

    attempts++;

    final remaining = (solver.end - time).abs();
    final isLastStep = 1.01 * stepSize >= remaining;
    final step = direction * (isLastStep ? remaining : stepSize);

    final slopes = tableau.slopes(
      function: function,
      time: time,
      values: values,
      stepSize: step,
      firstSlope: slope,
    );
    final nextValues = ButcherTableau.combine(
      values: values,
      slopes: slopes,
      weights: tableau.b,
      stepSize: step,
    );
    final error = scaledErrorNorm(
      error: pair.errorEstimate(slopes: slopes, stepSize: step),
      values: values,
      nextValues: nextValues,
      relativeTolerance: solver.relativeTolerance,
      absoluteTolerance: solver.absoluteTolerance,
    );

    if (error <= 1 && nextValues.every((value) => value.isFinite)) {
      time = isLastStep ? solver.end : time + step;
      values = nextValues;
      times.add(time);
      trajectory.add(values);
      slope = pair.firstSameAsLast ? slopes.last : function(time, values);
      derivatives.add(slope);
      if (pair.denseOutput != null) {
        denseOutput.add(pair.denseCoefficients(slopes: slopes, stepSize: step));
      }

      final largestFactor = rejected ? 1.0 : _maximumFactor;
      final factor = error == 0
          ? largestFactor
          : (_safetyFactor * math.pow(error, exponent)).clamp(
              _minimumFactor,
              largestFactor,
            );

      stepSize = step.abs() * factor;
      rejected = false;
    } else {
      // When the error is NaN or not larger than 1 (but the values are not
      // finite), the formula can't be used and the step is just shortened.
      final factor = error > 1 && error.isFinite
          ? math.max(_minimumFactor, _safetyFactor * math.pow(error, exponent))
          : _minimumFactor;

      stepSize = step.abs() * factor;
      rejected = true;
    }
  }

  if (pair.denseOutput == null) {
    return OdeSolution(
      times: times,
      values: trajectory,
      derivatives: derivatives,
      evaluations: evaluations,
    );
  }

  return denseOdeSolution(
    times: times,
    values: trajectory,
    derivatives: derivatives,
    evaluations: evaluations,
    denseOutput: denseOutput,
  );
}
