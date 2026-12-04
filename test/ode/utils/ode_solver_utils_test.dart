import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';
import 'package:test/test.dart';

import '../ode_test_utils.dart';

void main() {
  group('fixedStepSolve', () {
    final solver = ExplicitEuler(
      equations: ['1', 's'],
      variables: ['x', 'y'],
      initialValues: [0, 0],
      start: 0,
      end: 1,
      steps: 4,
      timeVariable: 's',
    );

    test('Calls the stepper once per step with the right arguments', () {
      final calls = <(double, List<double>, double)>[];

      final (:times, :values, :evaluations) = fixedStepSolve(
        solver,
        stepper:
            ({
              required function,
              required time,
              required values,
              required stepSize,
            }) {
              calls.add((time, values, stepSize));
              return [values[0] + 1, time];
            },
      );

      expect(times, orderedEquals([0, 0.25, 0.5, 0.75, 1]));
      expect(calls.map((call) => call.$1), orderedEquals(times.take(4)));
      expect(calls.map((call) => call.$3), everyElement(equals(0.25)));
      expect(calls.map((call) => call.$2), orderedEquals(values.take(4)));

      expect(values, hasLength(5));
      expectValues(values.first, [0, 0]);
      expectValues(values.last, [4, 0.75]);
      expect(evaluations, isZero);
    });

    test('Counts the evaluations of the equations', () {
      final (times: _, :values, :evaluations) = fixedStepSolve(
        solver,
        stepper:
            ({
              required function,
              required time,
              required values,
              required stepSize,
            }) {
              function(time, values);
              function(time, values);
              return function(time + stepSize, values);
            },
      );

      expect(evaluations, equals(12));
      expectValues(values.last, [1, 1]);
    });

    test('The initial values are copied', () {
      final (times: _, :values, evaluations: _) = fixedStepSolve(
        solver,
        stepper: ButcherTableau.euler.step,
      );

      values.first[0] = 10;
      expect(solver.initialValues, orderedEquals([0, 0]));
    });

    test('Throws when the solution is not finite', () {
      expect(
        () => fixedStepSolve(
          solver,
          stepper: ({
            required function,
            required time,
            required values,
            required stepSize,
          }) => time < 0.5 ? values : [double.nan, 0],
        ),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith('The solution at s = 0.75 is not finite: [NaN, 0.0].'),
          ),
        ),
      );
    });
  });
}
