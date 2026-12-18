import 'package:equations/src/ode/utils/butcher_tableau.dart';
import 'package:equations/src/ode/utils/embedded_butcher_tableau.dart';
import 'package:test/test.dart';

import '../ode_test_utils.dart';
import 'tableau_test_utils.dart';

void main() {
  group('EmbeddedButcherTableau', () {
    final pairs = {
      'Bogacki-Shampine': (EmbeddedButcherTableau.bogackiShampine, 4, 3, 2),
      'Runge-Kutta-Fehlberg': (
        EmbeddedButcherTableau.rungeKuttaFehlberg,
        6,
        4,
        5,
      ),
      'Dormand-Prince': (EmbeddedButcherTableau.dormandPrince, 7, 5, 4),
    };

    for (final MapEntry(key: name, value: (pair, stages, order, embedded))
        in pairs.entries) {
      test('$name: stages = $stages, orders = $order($embedded)', () {
        expect(pair.tableau.stages, equals(stages));
        expect(pair.embeddedWeights, hasLength(stages));
        expect(pair.order, equals(order));
        expect(pair.embeddedOrder, equals(embedded));

        expectConsistent(pair.tableau);
        expectOrder(pair.tableau, pair.tableau.b, order);
        expectOrder(pair.tableau, pair.embeddedWeights, embedded);
      });
    }

    test('The order of the error estimate is the lower order', () {
      expect(EmbeddedButcherTableau.bogackiShampine.errorOrder, equals(2));
      expect(EmbeddedButcherTableau.rungeKuttaFehlberg.errorOrder, equals(4));
      expect(EmbeddedButcherTableau.dormandPrince.errorOrder, equals(4));
    });

    test('First same as last', () {
      expect(EmbeddedButcherTableau.bogackiShampine.firstSameAsLast, isTrue);
      expect(EmbeddedButcherTableau.dormandPrince.firstSameAsLast, isTrue);
      expect(
        EmbeddedButcherTableau.rungeKuttaFehlberg.firstSameAsLast,
        isFalse,
      );

      // The last stage is an Euler step, evaluated at the values of the step
      const eulerStep = EmbeddedButcherTableau(
        tableau: ButcherTableau(
          a: [
            [],
            [1],
          ],
          b: [1, 0],
          c: [0, 1],
        ),
        embeddedWeights: [1 / 2, 1 / 2],
        order: 1,
        embeddedOrder: 2,
      );
      expect(eulerStep.firstSameAsLast, isTrue);

      const lastWeightNotZero = EmbeddedButcherTableau(
        tableau: ButcherTableau.heun,
        embeddedWeights: [1, 0],
        order: 2,
        embeddedOrder: 1,
      );
      expect(lastWeightNotZero.firstSameAsLast, isFalse);

      const lastStageNotAtTheEnd = EmbeddedButcherTableau(
        tableau: ButcherTableau(
          a: [
            [],
            [1],
          ],
          b: [1, 0],
          c: [0, 1 / 2],
        ),
        embeddedWeights: [0, 1],
        order: 1,
        embeddedOrder: 2,
      );
      expect(lastStageNotAtTheEnd.firstSameAsLast, isFalse);

      const rowNotEqualToWeights = EmbeddedButcherTableau(
        tableau: ButcherTableau(
          a: [
            [],
            [1 / 2],
            [1, 0],
          ],
          b: [0, 1, 0],
          c: [0, 1 / 2, 1],
        ),
        embeddedWeights: [1 / 2, 1 / 2, 0],
        order: 2,
        embeddedOrder: 1,
      );
      expect(rowNotEqualToWeights.firstSameAsLast, isFalse);
    });

    test('The last stage of a FSAL pair is evaluated at the new values', () {
      final points = <List<double>>[];
      List<double> function(double time, List<double> values) {
        points.add(values);
        return [values[0] * values[1] + time, -values[0]];
      }

      for (final pair in [
        EmbeddedButcherTableau.bogackiShampine,
        EmbeddedButcherTableau.dormandPrince,
      ]) {
        points.clear();
        final slopes = pair.tableau.slopes(
          function: function,
          time: 0.3,
          values: [1.1, -0.7],
          stepSize: 0.13,
        );
        final next = ButcherTableau.combine(
          values: [1.1, -0.7],
          slopes: slopes,
          weights: pair.tableau.b,
          stepSize: 0.13,
        );

        expect(points.last, orderedEquals(next));
      }
    });

    test('Only Dormand-Prince has a dense output', () {
      expect(EmbeddedButcherTableau.bogackiShampine.denseOutput, isNull);
      expect(EmbeddedButcherTableau.rungeKuttaFehlberg.denseOutput, isNull);
      expect(EmbeddedButcherTableau.dormandPrince.denseOutput, hasLength(7));
    });

    test('Dormand-Prince: the dense output at s = 1 is the solution', () {
      const pair = EmbeddedButcherTableau.dormandPrince;
      final weights = pair.denseOutput!
          .map((row) => row.fold<double>(0, (sum, d) => sum + d))
          .toList();

      expectValues(weights, pair.tableau.b, precision: 1e-15);
    });

    test('Dormand-Prince: the dense output has order 4', () {
      // The weights b_i(s) on a step of size h are a Runge-Kutta method on a
      // step of size s * h, whose coefficients are a_ij / s, c_i / s and
      // b_i(s) / s: this method must have order 4 for each s
      const pair = EmbeddedButcherTableau.dormandPrince;

      for (final s in [0.25, 0.5, 0.75]) {
        final scaled = ButcherTableau(
          a: pair.tableau.a
              .map((row) => row.map((value) => value / s).toList())
              .toList(),
          b: pair.tableau.b,
          c: pair.tableau.c.map((value) => value / s).toList(),
        );
        final weights = pair.denseOutput!.map((row) {
          var sum = 0.0;
          for (var j = row.length - 1; j >= 0; --j) {
            sum = sum * s + row[j];
          }

          return sum;
        }).toList();

        expectOrder(scaled, weights, 4);
      }
    });

    test('Dense coefficients', () {
      // With equal slopes, the solution is a straight line: y + s * h * k
      final linear = EmbeddedButcherTableau.dormandPrince.denseCoefficients(
        slopes: List.generate(7, (_) => [1, -2]),
        stepSize: 0.5,
      );

      expect(linear, hasLength(4));
      expectValues(linear[0], [0.5, -1]);
      expectValues(linear[1], [0, 0]);
      expectValues(linear[2], [0, 0]);
      expectValues(linear[3], [0, 0]);

      // Only the first slope: q_j = h * d_1j * k_1
      final first = EmbeddedButcherTableau.dormandPrince.denseCoefficients(
        slopes: List.generate(7, (i) => [if (i == 0) 1 else 0]),
        stepSize: 2,
      );

      expectValues(
        first.map((q) => q.first).toList(),
        EmbeddedButcherTableau.dormandPrince.denseOutput!.first
            .map((d) => 2 * d)
            .toList(),
      );
    });

    test('Error estimate', () {
      // b - b* = [-5/72, 1/12, 1/9, -1/8]
      final error = EmbeddedButcherTableau.bogackiShampine.errorEstimate(
        slopes: [
          [72, 0],
          [12, 1],
          [9, 0],
          [8, 2],
        ],
        stepSize: 2,
      );

      expectValues(error, [2 * (-5 + 1 + 1 - 1), 2 * (1 / 12 - 1 / 4)]);
    });
  });
}
