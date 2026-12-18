import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';
import 'ode_test_utils.dart';

void main() {
  group('Non-stiff problems', () {
    test('Arenstorf orbit', () {
      // The orbit is periodic, so the solution at the end of a period must be
      // equal to the initial values:
      // solve_ivp(arenstorf, (0, T), y0, method='DOP853', rtol=1e-13,
      //           atol=1e-13)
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

      // With the default tolerances, the satellite passes close to the Earth
      // with a large error, and the orbit doesn't close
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
      // RungeKutta4 needs many equally spaced steps, because the step size
      // is limited everywhere by the short time spent close to the Earth.
      // With 200001 evaluations, its error is about 1e-2, while DormandPrince
      // (with relative tolerance 1e-10) has an error of about 1e-6 with 6602
      // evaluations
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
      // solve_ivp(lorenz, (0, 2), [1, 1, 1], method='DOP853', rtol=1e-13,
      //           atol=1e-13)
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

      // The error at the end is larger than the tolerance, because the
      // errors of the steps grow quickly in a chaotic system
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

      // BogackiShampine has order 3, so it needs too many steps for a high
      // accuracy
      expect(
        () => create(BogackiShampine.new, 1e-10).solve(),
        throwsA(isA<OdeException>()),
      );
    });
  });

  group('Stiff problems', () {
    test('Stiff linear system', () {
      // The exact solution is exp(-t) * (1, 1) + exp(-1000 * t) * (1, -1)
      final exact = math.exp(-10) + math.exp(-10000);

      // solve_ivp(lin, (0, 10), [2, 0], method=m, rtol=1e-6, atol=1e-9)
      // Radau: 140 steps, BDF: 194 steps, LSODA: 224 steps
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

      // The fast component (1, -1) is damped, so both variables become
      // equal
      final [a, b] = rosenbrock.values.last;
      expect(a, MoreOrLessEquals(b, precision: 1e-15));
    });

    test('Stiff linear system with BackwardEuler', () {
      // Each step divides the component along (1, 1) by 1 + h and the one
      // along (1, -1) by 1 + 1000 * h, so the numerical solution is known
      // exactly. This checks the Jacobian matrix of a coupled system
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
      // solve_ivp(vdp, (0, 3000), [2, 0], method='Radau', rtol=1e-12,
      //           atol=1e-12)
      const reference = [-1.5106069367599182, 0.0011783800006992377];

      // solve_ivp(vdp, (0, 3000), [2, 0], method=m, rtol=1e-4, atol=1e-6)
      // Radau: 415 steps, x = -1.5106103402889468 (error 3e-6)
      // BDF: 712 steps, x = -1.5060045281551058 (error 5e-3)
      // LSODA: 920 steps, x = -1.5033668351408949 (error 7e-3)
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

      // With the default tolerances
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
      // solve_ivp(rob, (0, 1e4), [1, 0, 0], method='Radau', rtol=1e-12,
      //           atol=[1e-16, 1e-20, 1e-16])
      const reference = [
        0.10730042853780423,
        4.800166972571678e-07,
        0.892699091445497,
      ];

      // solve_ivp(rob, (0, 1e4), [1, 0, 0], method=m, rtol=1e-6, atol=1e-10)
      // Radau: 147 steps, BDF: 264 steps, LSODA: 419 steps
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
