import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';
import 'ode_test_utils.dart';

void main() {
  group('Non-stiff problems', () {
    test('Arenstorf orbit', () {
      const reference = [
        0.9939999999978285,
        -4.003071311931006e-12,
        -6.672772299987084e-10,
        -2.0015851067170285,
      ];

      final accurate = DormandPrince(
        equations: arenstorfEquations,
        variables: arenstorfVariables,
        initialValues: arenstorfInitialValues,
        start: 0,
        end: arenstorfPeriod,
        relativeTolerance: 1e-10,
        absoluteTolerance: 1e-12,
      ).solve();

      expectValues(accurate.values.last, reference, precision: 1e-6);

      final inaccurate = DormandPrince(
        equations: arenstorfEquations,
        variables: arenstorfVariables,
        initialValues: arenstorfInitialValues,
        start: 0,
        end: arenstorfPeriod,
      ).solve();

      expect(
        (inaccurate.values.last[2] - reference[2]).abs(),
        greaterThan(1e-3),
      );
    });

    test('Arenstorf orbit with fixed steps', () {
      final rungeKutta = RungeKutta4(
        equations: arenstorfEquations,
        variables: arenstorfVariables,
        initialValues: arenstorfInitialValues,
        start: 0,
        end: arenstorfPeriod,
        steps: 50000,
      ).solve();
      final dormandPrince = DormandPrince(
        equations: arenstorfEquations,
        variables: arenstorfVariables,
        initialValues: arenstorfInitialValues,
        start: 0,
        end: arenstorfPeriod,
        relativeTolerance: 1e-10,
        absoluteTolerance: 1e-12,
      ).solve();

      expectValues(rungeKutta.values.last, [
        0.9939999999978285,
        -4.003071311931006e-12,
        -6.672772299987084e-10,
        -2.0015851067170285,
      ], precision: 2e-2);
      expect(
        rungeKutta.evaluations,
        greaterThan(30 * dormandPrince.evaluations),
      );
    });

    test('Lorenz system', () {
      const reference = [
        -8.173499932241869,
        -9.562023686798726,
        24.620702049678968,
      ];

      AdaptiveOdeSolver create(
        AdaptiveOdeSolver Function({
          required List<String> equations,
          required List<String> variables,
          required List<double> initialValues,
          required double start,
          required double end,
          double relativeTolerance,
          double absoluteTolerance,
        })
        solver,
        double tolerance,
      ) => solver(
        equations: lorenzEquations,
        variables: lorenzVariables,
        initialValues: [1, 1, 1],
        start: 0,
        end: 2,
        relativeTolerance: tolerance,
        absoluteTolerance: tolerance * 1e-2,
      );

      for (final (solver, precision) in [
        (create(DormandPrince.new, 1e-10), 1e-8),
        (create(RungeKuttaFehlberg.new, 1e-10), 1e-6),
        (create(BogackiShampine.new, 1e-8), 1e-5),
      ]) {
        expectValues(
          solver.solve().values.last,
          reference,
          precision: precision,
        );
      }

      expect(
        () => create(BogackiShampine.new, 1e-10).solve(),
        throwsA(isA<OdeException>()),
      );
    });
  });

  group('Stiff problems', () {
    test('Stiff linear system', () {
      final exact = math.exp(-10) + math.exp(-10000);

      final rosenbrock = Rosenbrock23(
        equations: stiffLinearEquations,
        variables: stiffLinearVariables,
        initialValues: [2, 0],
        start: 0,
        end: 10,
      ).solve();

      expect(rosenbrock.times.length, lessThan(500));
      for (final value in rosenbrock.values.last) {
        expect((value - exact).abs() / exact, lessThan(1e-3));
      }

      final [a, b] = rosenbrock.values.last;
      expect(a, MoreOrLessEquals(b, precision: 1e-15));
    });

    test('Stiff linear system with BackwardEuler', () {
      final OdeSolution(:values) = BackwardEuler(
        equations: stiffLinearEquations,
        variables: stiffLinearVariables,
        initialValues: [2, 0],
        start: 0,
        end: 10,
      ).solve();

      final slow = math.pow(1.1, -100).toDouble();
      final fast = math.pow(101, -100).toDouble();
      final [a, b] = values.last;

      expect((a - (slow + fast)).abs() / slow, lessThan(1e-12));
      expect((b - (slow - fast)).abs() / slow, lessThan(1e-12));
    });

    test('Van der Pol oscillator', () {
      const reference = [-1.5106069367599182, 0.0011783800006992377];

      final OdeSolution(:times, :values) = Rosenbrock23(
        equations: ['v', '1000*(1 - x^2)*v - x'],
        variables: ['x', 'v'],
        initialValues: [2, 0],
        start: 0,
        end: 3000,
        relativeTolerance: 1e-4,
        absoluteTolerance: 1e-6,
      ).solve();

      expect(times.length, lessThan(1100));
      expectValues(values.last, reference, precision: 2e-3);

      final accurate = Rosenbrock23(
        equations: ['v', '1000*(1 - x^2)*v - x'],
        variables: ['x', 'v'],
        initialValues: [2, 0],
        start: 0,
        end: 3000,
      ).solve();

      expectValues(accurate.values.last, reference, precision: 1e-4);
    });

    test("Robertson's chemical reactions on a long interval", () {
      const reference = [
        0.10730042853780423,
        4.800166972571678e-07,
        0.892699091445497,
      ];

      final OdeSolution(:times, :values) = Rosenbrock23(
        equations: [
          '-0.04*a + 10000*b*c',
          '0.04*a - 10000*b*c - 30000000*b^2',
          '30000000*b^2',
        ],
        variables: ['a', 'b', 'c'],
        initialValues: [1, 0, 0],
        start: 0,
        end: 10000,
        absoluteTolerance: 1e-10,
      ).solve();

      expect(times.length, lessThan(700));
      final [a, b, c] = values.last;
      expect(a, MoreOrLessEquals(reference[0], precision: 5e-6));
      expect(b, MoreOrLessEquals(reference[1], precision: 1e-10));
      expect(c, MoreOrLessEquals(reference[2], precision: 5e-6));
    });
  });
}
