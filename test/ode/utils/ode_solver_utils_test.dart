import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';
import 'package:equations/src/ode/utils/ode_solver_utils.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';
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
      final calls = <(double, List<double>, double, List<double>)>[];

      final OdeSolution(
        :times,
        :values,
        :derivatives,
        :evaluations,
      ) = fixedStepSolve(
        solver,
        stepper:
            ({
              required function,
              required time,
              required values,
              required stepSize,
              required firstSlope,
            }) {
              calls.add((time, values, stepSize, firstSlope));
              return [values[0] + 1, time];
            },
      );

      expect(times, orderedEquals([0, 0.25, 0.5, 0.75, 1]));
      expect(calls.map((call) => call.$1), orderedEquals(times.take(4)));
      expect(calls.map((call) => call.$3), everyElement(equals(0.25)));
      expect(
        calls.map((call) => call.$2).toList(),
        equals(values.take(4).toList()),
      );
      expect(
        calls.map((call) => call.$4).toList(),
        equals(derivatives.take(4).toList()),
      );

      expect(values, hasLength(5));
      expectValues(values.first, [0, 0]);
      expectValues(values.last, [4, 0.75]);

      // The derivatives of x and y are 1 and s, evaluated once at each time
      expect(derivatives, hasLength(5));
      for (var i = 0; i < times.length; ++i) {
        expectValues(derivatives[i], [1, times[i]]);
      }
      expect(evaluations, equals(5));
    });

    test('Counts the evaluations of the equations', () {
      final OdeSolution(:values, :evaluations) = fixedStepSolve(
        solver,
        stepper:
            ({
              required function,
              required time,
              required values,
              required stepSize,
              required firstSlope,
            }) {
              function(time, values);
              function(time, values);
              return function(time + stepSize, values);
            },
      );

      // 3 evaluations per step and one at each of the 5 times
      expect(evaluations, equals(12 + 5));
      expectValues(values.last, [1, 1]);
    });

    test('The solution cannot be modified', () {
      final OdeSolution(:values) = fixedStepSolve(
        solver,
        stepper: ButcherTableau.euler.step,
      );

      expect(() => values.first[0] = 10, throwsUnsupportedError);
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
            required firstSlope,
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

  group('scaledErrorNorm', () {
    test('Root mean square of the scaled errors', () {
      final norm = scaledErrorNorm(
        error: [1e-6, 2e-6],
        values: [1, -2],
        nextValues: [3, 1],
        relativeTolerance: 1e-6,
        absoluteTolerance: 1e-6,
      );

      // The scales are 1e-6 + 1e-6 * 3 and 1e-6 + 1e-6 * 2
      expect(
        norm,
        MoreOrLessEquals(math.sqrt((1 / 16 + 4 / 9) / 2)),
      );
    });

    test('NaN when a value is NaN', () {
      final norm = scaledErrorNorm(
        error: [1e-6],
        values: [1],
        nextValues: [double.nan],
        relativeTolerance: 1e-6,
        absoluteTolerance: 1e-6,
      );

      expect(norm, isNaN);
    });
  });

  group('initialStepSize', () {
    double estimate(
      OdeFunction function, {
      List<double> values = const [1],
      double direction = 1,
      double maximumStepSize = 10,
    }) => initialStepSize(
      function: function,
      time: 2,
      values: values,
      slope: function(2, values),
      direction: direction,
      order: 5,
      relativeTolerance: 1e-6,
      absoluteTolerance: 1e-9,
      maximumStepSize: maximumStepSize,
    );

    test("y' = y", () {
      final calls = <(double, List<double>)>[];
      List<double> function(double time, List<double> values) {
        calls.add((time, values));
        return values;
      }

      // The first guess is 0.01 and the second one is (0.01 * scale)^(1/6)
      final size = estimate(function);
      const scale = 1e-9 + 1e-6;

      expect(
        size,
        MoreOrLessEquals(
          math.pow(0.01 * scale, 1 / 6).toDouble(),
          precision: 1e-9,
        ),
      );
      expect(calls, hasLength(2));
      expect(calls.last.$1, const MoreOrLessEquals(2.01, precision: 1e-15));
      expectValues(calls.last.$2, [1.01], precision: 1e-15);
    });

    test('Goes backwards when the direction is negative', () {
      final calls = <double>[];
      List<double> function(double time, List<double> values) {
        calls.add(time);
        return values;
      }

      estimate(function, direction: -1);
      expect(calls.last, const MoreOrLessEquals(1.99, precision: 1e-15));
    });

    test('Constant solution', () {
      List<double> function(double time, List<double> values) => [0];

      expect(estimate(function, values: [3]), equals(1e-6));
      expect(estimate(function, values: [0]), equals(1e-6));
    });

    test('Never larger than the maximum step size', () {
      List<double> function(double time, List<double> values) => [0];
      List<double> linear(double time, List<double> values) => [1];

      expect(estimate(function, maximumStepSize: 1e-8), equals(1e-8));
      expect(estimate(linear, maximumStepSize: 1e-3), equals(1e-3));
    });

    test('Uses the first guess when the function is not finite', () {
      List<double> function(double time, List<double> values) =>
          time == 2 ? [1] : [double.nan];

      expect(
        estimate(function),
        const MoreOrLessEquals(0.01, precision: 1e-15),
      );
    });
  });

  group('adaptiveSolve', () {
    final pairs = {
      EmbeddedButcherTableau.bogackiShampine: 3,
      EmbeddedButcherTableau.rungeKuttaFehlberg: 6,
      EmbeddedButcherTableau.dormandPrince: 6,
    };

    test('Evaluations per step and step size growth', () {
      // The error of y' = 1 is zero, so each step is 5 times longer than the
      // previous one: 0.01, 0.05, 0.25 and then the remaining 0.69
      final solver = DormandPrince(
        equations: ['1'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        initialStepSize: 0.01,
      );

      for (final MapEntry(key: pair, value: evaluationsPerStep)
          in pairs.entries) {
        final OdeSolution(:times, :values, :evaluations) = adaptiveSolve(
          solver,
          pair: pair,
        );

        expectValues(times, [0, 0.01, 0.06, 0.31, 1], precision: 1e-15);
        expect(times.last, equals(1));
        expectValues(values.last, [1], precision: 1e-15);
        expect(evaluations, equals(1 + 4 * evaluationsPerStep));
      }
    });

    test('The last step is extended by up to 1%', () {
      final OdeSolution(:times, :evaluations) = adaptiveSolve(
        DormandPrince(
          equations: ['1'],
          variables: ['y'],
          initialValues: [0],
          start: 0,
          end: 1,
          initialStepSize: 0.995,
        ),
        pair: EmbeddedButcherTableau.dormandPrince,
      );

      expect(times, orderedEquals([0, 1]));
      expect(evaluations, equals(7));
    });

    test('Interpolates with the dense output of the pair', () {
      // The same pair without dense output, which uses Hermite interpolation
      const dormandPrince = EmbeddedButcherTableau.dormandPrince;
      final hermite = EmbeddedButcherTableau(
        tableau: dormandPrince.tableau,
        embeddedWeights: dormandPrince.embeddedWeights,
        order: dormandPrince.order,
        embeddedOrder: dormandPrince.embeddedOrder,
      );
      final solver = DormandPrince(
        equations: ['-2*t*y'],
        variables: ['y'],
        initialValues: [1],
        start: 0,
        end: 2,
      );

      // The maximum error of the interpolation, y = exp(-t^2)
      double maximumError(OdeSolution solution) =>
          List<double>.generate(201, (i) => i / 100)
              .map(
                (t) => (solution.evaluateAt(t).first - math.exp(-t * t)).abs(),
              )
              .reduce(math.max);

      final dense = adaptiveSolve(solver, pair: dormandPrince);
      final cubic = adaptiveSolve(solver, pair: hermite);

      // Same steps, different interpolation
      expect(dense.times, orderedEquals(cubic.times));
      expect(dense.evaluations, equals(cubic.evaluations));
      expect(maximumError(dense), lessThan(1e-5));
      expect(maximumError(cubic), greaterThan(10 * maximumError(dense)));
    });

    test('Rejects the steps that are too long', () {
      final OdeSolution(:times, :values) = adaptiveSolve(
        DormandPrince(
          equations: ['-2*t*y'],
          variables: ['y'],
          initialValues: [1],
          start: 0,
          end: 2,
          initialStepSize: 2,
        ),
        pair: EmbeddedButcherTableau.dormandPrince,
      );

      expect(times[1], lessThan(2));
      expectValues(values.last, [math.exp(-4)], precision: 1e-7);
    });

    test('Throws when the equations cannot be evaluated at the start', () {
      expect(
        () => adaptiveSolve(
          DormandPrince(
            equations: ['sqrt(t - 1)'],
            variables: ['y'],
            initialValues: [0],
            start: 0,
            end: 2,
          ),
          pair: EmbeddedButcherTableau.dormandPrince,
        ),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith("Couldn't evaluate the equations at t = 0.0"),
          ),
        ),
      );
    });

    test('Throws when the step size becomes too small', () {
      // Both solutions stop existing at t = 1
      for (final equation in ['y^2', 'sqrt(1 - t)']) {
        expect(
          () => adaptiveSolve(
            DormandPrince(
              equations: [equation],
              variables: ['y'],
              initialValues: [1],
              start: 0,
              end: 2,
            ),
            pair: EmbeddedButcherTableau.dormandPrince,
          ),
          throwsA(
            isA<OdeException>().having(
              (exception) => exception.message,
              'message',
              startsWith('The step size became too small at t = '),
            ),
          ),
        );
      }
    });

    test('Rejects the steps whose values are not finite', () {
      // The error estimate is negligible, but the solution overflows after
      // t = (1.7976931348623157e308 - 1.797e308) / 1e305, which is about 0.69
      expect(
        () => adaptiveSolve(
          DormandPrince(
            equations: ['10^305'],
            variables: ['y'],
            initialValues: [1.797e308],
            start: 0,
            end: 1000,
            initialStepSize: 1000,
          ),
          pair: EmbeddedButcherTableau.dormandPrince,
        ),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith('The step size became too small at t = 0.69'),
          ),
        ),
      );
    });

    test('Throws when the maximum number of steps is reached', () {
      expect(
        () => adaptiveSolve(
          DormandPrince(
            equations: ['-1000*(y - cos(t))'],
            variables: ['y'],
            initialValues: [0],
            start: 0,
            end: 10,
            maxSteps: 100,
          ),
          pair: EmbeddedButcherTableau.dormandPrince,
        ),
        throwsA(
          isA<OdeException>().having(
            (exception) => exception.message,
            'message',
            startsWith('The maximum number of steps (100) has been reached'),
          ),
        ),
      );
    });
  });

  group('adaptiveSolveWith', () {
    // y' = 1, whose solution y = t is computed exactly by an Euler step
    final solver = DormandPrince(
      equations: ['1'],
      variables: ['y'],
      initialValues: [0],
      start: 0,
      end: 1,
      initialStepSize: 0.01,
    );

    AdaptiveStepper eulerStepper({
      bool returnsEndSlope = false,
      List<List<double>>? Function(double stepSize)? dense,
      List<double> error = const [0],
      List<(double, double)>? calls,
    }) =>
        ({
          required function,
          required time,
          required values,
          required stepSize,
          required firstSlope,
        }) {
          calls?.add((time, stepSize));

          return (
            values: [values.first + stepSize * firstSlope.first],
            error: error,
            endSlope: returnsEndSlope ? [1.0] : null,
            denseCoefficients: dense?.call(stepSize),
          );
        };

    test('Calls the stepper with the right arguments', () {
      final calls = <(double, double)>[];
      final OdeSolution(:times, :values) = adaptiveSolveWith(
        solver,
        stepper: eulerStepper(calls: calls),
        order: 1,
        errorOrder: 1,
      );

      expectValues(times, [0, 0.01, 0.06, 0.31, 1], precision: 1e-15);
      expectValues(
        calls.map((call) => call.$1).toList(),
        times.take(4).toList(),
        precision: 1e-15,
      );
      expectValues(
        calls.map((call) => call.$2).toList(),
        [0.01, 0.05, 0.25, 0.69],
        precision: 1e-15,
      );
      expectValues(values.last, [1], precision: 1e-15);
    });

    test('Evaluates the slope at the end only when it is not returned', () {
      final withoutEndSlope = adaptiveSolveWith(
        solver,
        stepper: eulerStepper(),
        order: 1,
        errorOrder: 1,
      );
      final withEndSlope = adaptiveSolveWith(
        solver,
        stepper: eulerStepper(returnsEndSlope: true),
        order: 1,
        errorOrder: 1,
      );

      expect(withoutEndSlope.evaluations, equals(1 + 4));
      expect(withEndSlope.evaluations, equals(1));
      expect(withEndSlope.derivatives, everyElement(equals([1])));
    });

    test('The step size depends on the order of the error', () {
      // The solution of y' = 0 is zero, so the scaled error is the error
      // divided by the absolute tolerance, which is 1/32. The step size is
      // multiplied by 0.9 * 32^(1 / (q + 1)), which is 1.8 when q = 4
      final constant = DormandPrince(
        equations: ['0'],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: 1,
        initialStepSize: 0.01,
      );
      final OdeSolution(:times) = adaptiveSolveWith(
        constant,
        stepper: eulerStepper(error: [constant.absoluteTolerance / 32]),
        order: 1,
        errorOrder: 4,
      );

      expect(times[2] - times[1], const MoreOrLessEquals(0.018));
    });

    test('Interpolates with the dense output of every step', () {
      // The polynomial y + s * h + s^2 * h is not the exact solution, so it
      // can be told apart from Hermite interpolation (which is exact)
      List<List<double>> dense(double stepSize) => [
        [stepSize],
        [stepSize],
      ];

      final withDenseOutput = adaptiveSolveWith(
        solver,
        stepper: eulerStepper(dense: dense),
        order: 1,
        errorOrder: 1,
      );
      expectValues(
        withDenseOutput.evaluateAt(0.005),
        [0.0075],
        precision: 1e-15,
      );

      // When a step has no dense output, Hermite interpolation is used
      var isFirstStep = true;
      final withoutDenseOutput = adaptiveSolveWith(
        solver,
        stepper: eulerStepper(
          dense: (stepSize) {
            final coefficients = isFirstStep ? null : dense(stepSize);
            isFirstStep = false;

            return coefficients;
          },
        ),
        order: 1,
        errorOrder: 1,
      );
      expectValues(
        withoutDenseOutput.evaluateAt(0.5),
        [0.5],
        precision: 1e-15,
      );
    });
  });
}
