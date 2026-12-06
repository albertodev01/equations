import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';
import 'tableau_test_utils.dart';

void main() {
  group('ButcherTableau', () {
    final tableaus = {
      'Euler': (ButcherTableau.euler, 1, 1),
      'Heun': (ButcherTableau.heun, 2, 2),
      'Midpoint': (ButcherTableau.midpoint, 2, 2),
      'Runge-Kutta 4': (ButcherTableau.rungeKutta4, 4, 4),
    };

    for (final MapEntry(key: name, value: (tableau, stages, order))
        in tableaus.entries) {
      test('$name: stages = $stages, order = $order', () {
        expect(tableau.stages, equals(stages));
        expectConsistent(tableau);
        expectOrder(tableau, tableau.b, order);
      });
    }

    test("A step of y' = y is the Taylor polynomial of e^h", () {
      List<double> function(double time, List<double> values) => values;

      // With h = 1, a method of order p gives 1 + 1 + 1/2! + ... + 1/p!
      final expected = {
        ButcherTableau.euler: 2.0,
        ButcherTableau.heun: 2.5,
        ButcherTableau.midpoint: 2.5,
        ButcherTableau.rungeKutta4: 1 + 1 + 1 / 2 + 1 / 6 + 1 / 24,
      };

      for (final MapEntry(key: tableau, :value) in expected.entries) {
        final next = tableau.step(
          function: function,
          time: 0,
          values: [1],
          stepSize: 1,
        );
        expect(next, hasLength(1));
        expect(next.first, MoreOrLessEquals(value, precision: 1.0e-15));
      }
    });

    test('The slopes are evaluated at the right times and points', () {
      final calls = <(double, List<double>)>[];
      List<double> function(double time, List<double> values) {
        calls.add((time, values));
        return [time, 2 * values[1]];
      }

      final slopes = ButcherTableau.rungeKutta4.slopes(
        function: function,
        time: 1,
        values: [0, 1],
        stepSize: 0.5,
      );

      expect(calls.map((call) => call.$1), orderedEquals([1, 1.25, 1.25, 1.5]));
      expect(calls[1].$2, orderedEquals([0.25, 1.5]));
      expect(calls[2].$2, orderedEquals([0.3125, 1.75]));
      expect(calls[3].$2, orderedEquals([0.625, 2.75]));

      expect(slopes, hasLength(4));
      expect(slopes[0], orderedEquals([1, 2]));
      expect(slopes[1], orderedEquals([1.25, 3]));
      expect(slopes[2], orderedEquals([1.25, 3.5]));
      expect(slopes[3], orderedEquals([1.5, 5.5]));
    });

    test('Combining the slopes', () {
      final values = ButcherTableau.combine(
        values: [1, 2],
        slopes: [
          [1, 0],
          [3, -2],
        ],
        weights: [0.5, 0.5],
        stepSize: 2,
      );

      expect(values, orderedEquals([5, 0]));
    });
  });
}
