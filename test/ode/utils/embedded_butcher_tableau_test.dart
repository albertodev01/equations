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
