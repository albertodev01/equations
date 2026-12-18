import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/ode/ode_solution.dart';
import 'package:test/test.dart';

import 'ode_test_utils.dart';

/// Returns an [OdeSolution] with the exact values and derivatives of
/// `y = t^3 - 2t` at the given [times].
OdeSolution _cubic(List<double> times) => OdeSolution(
  times: times,
  values: times.map((t) => [t * t * t - 2 * t]).toList(),
  derivatives: times.map((t) => [3 * t * t - 2]).toList(),
  evaluations: times.length,
);

/// Checks that [create] throws an [OdeException] whose message starts with
/// [message].
void _expectThrows(OdeSolution Function() create, String message) {
  expect(
    create,
    throwsA(
      isA<OdeException>().having(
        (exception) => exception.message,
        'message',
        startsWith(message),
      ),
    ),
  );
}

void main() {
  group('OdeSolution', () {
    test('Smoke test', () {
      final times = [0.0, 0.5, 1.0];
      final values = [
        [1.0, 2.0],
        [3.0, 4.0],
        [5.0, 6.0],
      ];
      final derivatives = [
        [-1.0, -2.0],
        [-3.0, -4.0],
        [-5.0, -6.0],
      ];

      final solution = OdeSolution(
        times: times,
        values: values,
        derivatives: derivatives,
        evaluations: 7,
      );

      expect(solution.times, orderedEquals(times));
      expect(solution.values, equals(values));
      expect(solution.derivatives, equals(derivatives));
      expect(solution.evaluations, equals(7));

      final OdeSolution(times: t, values: v, derivatives: d, :evaluations) =
          solution;
      expect(t, orderedEquals(times));
      expect(v, equals(values));
      expect(d, equals(derivatives));
      expect(evaluations, equals(7));
    });

    test('The lists are copied and cannot be modified', () {
      final times = [0.0, 1.0];
      final values = [
        [1.0],
        [2.0],
      ];
      final derivatives = [
        [3.0],
        [4.0],
      ];

      final solution = OdeSolution(
        times: times,
        values: values,
        derivatives: derivatives,
        evaluations: 0,
      );

      times[0] = -1;
      values[0][0] = -1;
      derivatives[1] = [-1];
      expect(solution.times, orderedEquals([0.0, 1.0]));
      expect(solution.values.first, orderedEquals([1.0]));
      expect(solution.derivatives.last, orderedEquals([4.0]));

      expect(() => solution.times[0] = 2, throwsUnsupportedError);
      expect(() => solution.values[0] = [2], throwsUnsupportedError);
      expect(() => solution.values[0][0] = 2, throwsUnsupportedError);
      expect(() => solution.derivatives[0] = [2], throwsUnsupportedError);
      expect(() => solution.derivatives[0][0] = 2, throwsUnsupportedError);
    });

    test('There must be at least two times', () {
      _expectThrows(
        () => OdeSolution(
          times: [0],
          values: [
            [1],
          ],
          derivatives: [
            [1],
          ],
          evaluations: 0,
        ),
        'There must be at least two times.',
      );
    });

    test('The times must be strictly monotonic', () {
      const message = 'The times must be strictly increasing or strictly';
      final cases = [
        [0.0, 0.0],
        [0.0, 1.0, 1.0],
        [0.0, 1.0, 0.5],
        [1.0, 0.0, 0.5],
        [0.0, double.nan],
        [double.nan, 0.0, 1.0],
      ];

      for (final times in cases) {
        _expectThrows(() => _cubic(times), message);
      }
    });

    test('There must be values and derivatives for each time', () {
      _expectThrows(
        () => OdeSolution(
          times: [0, 1, 2],
          values: [
            [1],
            [2],
          ],
          derivatives: [
            [1],
            [2],
            [3],
          ],
          evaluations: 0,
        ),
        'There must be 3 values and derivatives (one for each time) but there '
        'are 2 values and 3 derivatives.',
      );
      _expectThrows(
        () => OdeSolution(
          times: [0, 1],
          values: [
            [1],
            [2],
          ],
          derivatives: [
            [1],
          ],
          evaluations: 0,
        ),
        'There must be 2 values and derivatives (one for each time) but there '
        'are 2 values and 1 derivatives.',
      );
    });

    test('The values and the derivatives must have the same length', () {
      const message = 'The values and the derivatives at each time must be';
      final cases = [
        ([<double>[], <double>[]], [<double>[], <double>[]]),
        (
          [
            [1.0],
            [1.0, 2.0],
          ],
          [
            [1.0],
            [1.0],
          ],
        ),
        (
          [
            [1.0, 2.0],
            [1.0, 2.0],
          ],
          [
            [1.0, 2.0],
            [1.0],
          ],
        ),
      ];

      for (final (values, derivatives) in cases) {
        _expectThrows(
          () => OdeSolution(
            times: [0, 1],
            values: values,
            derivatives: derivatives,
            evaluations: 0,
          ),
          message,
        );
      }
    });
  });

  group('OdeSolution.evaluateAt', () {
    test('Returns a copy of the values at the times', () {
      final times = [0.0, 0.3, 1.0, 1.5];
      final solution = _cubic(times);

      for (var i = 0; i < times.length; ++i) {
        final values = solution.evaluateAt(times[i]);

        expect(values, orderedEquals(solution.values[i]));

        values[0] = 100;
        expect(solution.values[i].first, isNot(equals(100)));
      }
    });

    test('Is exact for cubic polynomials', () {
      final solution = _cubic([0, 0.3, 1, 1.5, 2.5]);

      for (var n = 0; n <= 50; ++n) {
        final t = n * 0.05;
        expectValues(solution.evaluateAt(t), [t * t * t - 2 * t]);
      }
    });

    test('Works when the times are decreasing', () {
      final solution = _cubic([2.5, 1.5, 1, 0.3, 0]);

      for (var n = 0; n <= 50; ++n) {
        final t = n * 0.05;
        expectValues(solution.evaluateAt(t), [t * t * t - 2 * t]);
      }
    });

    test('Interpolates each variable of a system', () {
      // x = t^2 and y = 1 - t^3
      final times = [-1.0, 0.0, 0.5, 2.0];
      final solution = OdeSolution(
        times: times,
        values: times.map((t) => [t * t, 1 - t * t * t]).toList(),
        derivatives: times.map((t) => [2 * t, -3 * t * t]).toList(),
        evaluations: 0,
      );

      for (final t in [-0.7, -0.2, 0.1, 0.25, 1.2, 1.9]) {
        expectValues(solution.evaluateAt(t), [t * t, 1 - t * t * t]);
      }
    });

    test('The interpolation error is proportional to h^4', () {
      // The maximum error on sin(t) from 0 to 1 with n equally spaced
      // intervals, checked at 10 points per interval
      double maximumError(int n) {
        final times = List<double>.generate(n + 1, (i) => i / n);
        final solution = OdeSolution(
          times: times,
          values: times.map((t) => [math.sin(t)]).toList(),
          derivatives: times.map((t) => [math.cos(t)]).toList(),
          evaluations: 0,
        );

        return List<double>.generate(10 * n + 1, (i) => i / (10 * n))
            .map((t) => (solution.evaluateAt(t).first - math.sin(t)).abs())
            .reduce(math.max);
      }

      final errors = [5, 10, 20].map(maximumError).toList();

      for (var i = 0; i < errors.length - 1; ++i) {
        final order = math.log(errors[i] / errors[i + 1]) / math.ln2;
        expect(order, closeTo(4, 0.1));
      }
    });

    test('Throws when the time is outside the interval', () {
      final increasing = _cubic([0, 1, 2]);
      final decreasing = _cubic([2, 1, 0]);

      for (final solution in [increasing, decreasing]) {
        for (final time in [-0.1, 2.1, double.nan, double.infinity]) {
          expect(
            () => solution.evaluateAt(time),
            throwsA(
              isA<OdeException>().having(
                (exception) => exception.message,
                'message',
                startsWith('The time $time is outside the interval'),
              ),
            ),
          );
        }
      }
    });
  });

  group('denseOdeSolution', () {
    // y = t^2: on [0, 1], y(s) = s^2 and on [1, 3], y(1 + 2s) = 1 + 4s + 4s^2.
    // The derivatives are wrong on purpose, to check that they're not used
    OdeSolution create() => denseOdeSolution(
      times: [0, 1, 3],
      values: [
        [0],
        [1],
        [9],
      ],
      derivatives: [
        [0],
        [0],
        [0],
      ],
      evaluations: 0,
      denseOutput: [
        [
          [0],
          [1],
        ],
        [
          [4],
          [4],
        ],
      ],
    );

    test('Interpolates with the given polynomials', () {
      final solution = create();

      for (var n = 0; n <= 30; ++n) {
        final t = n * 0.1;
        expectValues(solution.evaluateAt(t), [t * t]);
      }
    });

    test('Validates the solution', () {
      _expectThrows(
        () => denseOdeSolution(
          times: [0, 0],
          values: [
            [0],
            [1],
          ],
          derivatives: [
            [0],
            [0],
          ],
          evaluations: 0,
          denseOutput: [
            [
              [1],
            ],
          ],
        ),
        'The times must be strictly increasing or strictly',
      );
    });

    test('There must be a polynomial for each interval', () {
      _expectThrows(
        () => denseOdeSolution(
          times: [0, 1, 2],
          values: [
            [0],
            [1],
            [2],
          ],
          derivatives: [
            [1],
            [1],
            [1],
          ],
          evaluations: 0,
          denseOutput: [
            [
              [1],
            ],
          ],
        ),
        'There must be 2 dense output polynomials (one for each interval) but '
        'there are 1.',
      );
    });
  });
}
