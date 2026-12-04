import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';

/// Makes a step of a fixed-step method: given the right-hand side [function],
/// the current [time] and [values], and the [stepSize], it returns the values
/// at `time + stepSize`.
typedef OdeStepper = List<double> Function({
  required OdeFunction function,
  required double time,
  required List<double> values,
  required double stepSize,
});

/// Solves the given [solver] by making [FixedStepOdeSolver.steps] steps with
/// [stepper].
///
/// The times are `start + n * h`, where `h = (end - start) / steps`, except
/// for the last one which is exactly `end`. Each step goes from one time to
/// the next one, so the step size is `h` up to rounding errors. The number of
/// evaluations counts every call to [OdeSolver.evaluateOn] made by [stepper].
///
/// Throws an [OdeException] if the values computed by a step are NaN or
/// infinite.
OdeResult fixedStepSolve(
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

  for (var n = 0; n < steps; ++n) {
    final next = stepper(
      function: function,
      time: times[n],
      values: values[n],
      stepSize: times[n + 1] - times[n],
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
  }

  return (times: times, values: values, evaluations: evaluations);
}
