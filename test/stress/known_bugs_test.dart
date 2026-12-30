import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

void main() {
  group('Polynomials', () {
    test('Degree 5 or more: roots with very different magnitudes', () {
      // The roots are finite, but they are returned as NaN and infinite values
      // because the powers of the largest one overflow.
      final polynomials = <List<double>>[
        // About -1e70, 1, 2, 3 and 4
        [1e-35, 1e35, -10e35, 35e35, -50e35, 24e35],
        // About -1e40 and the 7th roots of 1
        [1e-20, 1e20, 0, 0, 0, 0, 0, 0, -1e20],
        // About -1e35 and the 9th roots of 1
        [1e-15, 1e20, 0, 0, 0, 0, 0, 0, 0, 0, -1e20],
      ];

      for (final coefficients in polynomials) {
        final polynomial = Algebraic.fromReal(coefficients);
        final roots = polynomial.solutions();

        expect(
          vietaError(polynomial.coefficients, roots),
          lessThan(1e-10),
          reason: '$coefficients has the roots $roots',
        );
      }
    });

    test('Cubic: roots more than 150 orders of magnitude apart', () {
      // The roots are -1e160, -1 and 1
      final cubic = Cubic.realEquation(a: 1e-80, b: 1e80, d: -1e80);
      final roots = cubic.solutions();

      expect(
        vietaError(cubic.coefficients, roots),
        lessThan(1e-10),
        reason: '$roots',
      );
    });

    test('Quadratic: -b/2a underflows to zero', () {
      // It throws an UnsupportedError
      final roots = Quadratic.realEquation(a: 1e200, b: 1e-200).solutions();
      expect(roots, everyElement(equals(const Complex.zero())));
    });

    test('Quadratic: b/a or c/a overflows', () {
      // They throw an UnsupportedError. The first equation has a root that
      // can't be represented by a double, but the other one is -1e-200.
      final roots = Quadratic.realEquation(a: 1e-200, b: 1e200, c: 1);
      expect(
        roots.solutions().map((root) => root.real / 1e-200),
        contains(closeTo(-1, 1e-10)),
      );

      // Both roots have a modulus of 1e200
      final roots2 = Quadratic.realEquation(a: 1e-200, b: 1, c: 1e200);
      expect(
        roots2.solutions().map((root) => root.abs() / 1e200),
        everyElement(closeTo(1, 1e-10)),
      );

      // This one returns infinite values instead of +/- 1e200
      final roots3 = Quadratic.realEquation(a: 1e-200, c: -1e200);
      expect(
        roots3.solutions().map((root) => root.abs() / 1e200),
        everyElement(closeTo(1, 1e-10)),
      );
    });

    test('Quadratic: 2a overflows', () {
      // The roots are 1 and 0.5
      final roots = Quadratic.realEquation(a: 1e308, b: -1.5e308, c: 5e307);
      final values = roots.solutions().map((root) => root.real);
      expect(values, contains(closeTo(1, 1e-14)));
      expect(values, contains(closeTo(0.5, 1e-14)));
    });

    test('Quadratic: the roots are NaN when a coefficient is not finite', () {
      for (final value in [double.nan, double.infinity]) {
        for (final quadratic in [
          Quadratic.realEquation(a: value, b: 1, c: 1),
          Quadratic.realEquation(b: value, c: 1),
          Quadratic.realEquation(b: 1, c: value),
        ]) {
          expect(
            quadratic.solutions().map((root) => root.real),
            everyElement(isNaN),
          );
        }
      }
    });
  });

  group('Matrices', () {
    test('The eigenvalues of 2x2 symmetric matrices are real', () {
      // When they are very close, rounding errors can make the discriminant
      // of the characteristic polynomial negative. A pair of complex conjugate
      // values, with an imaginary part of about 1e-8, is then returned.
      final generator = Generator(1);
      for (var i = 0; i < 1000; ++i) {
        final center = generator.uniform(-2, 2);
        final a = center + generator.uniform(-1e-9, 1e-9);
        final b = generator.uniform(-1e-9, 1e-9);
        final d = center + generator.uniform(-1e-9, 1e-9);

        final matrix = realMatrix([
          [a, b],
          [b, d],
        ]);
        expect(
          matrix.eigenvalues().map((value) => value.imaginary),
          everyElement(equals(0)),
          reason: '$matrix',
        );
      }
    });

    test('The smallest eigenvalue of 2x2 symmetric matrices is accurate', () {
      for (final (a, b, d, expected) in [
        (1.0, 0.0, 1e-20, 1e-20),
        (-1.0, 0.0, 1e-20, 1e-20),
        (1.0, 1e-10, 1e-15, 9.9999e-16),
      ]) {
        final real = realMatrix([
          [a, b],
          [b, d],
        ]);
        final complex = complexMatrix([
          [Complex.fromReal(a), Complex(0, b)],
          [Complex(0, -b), Complex.fromReal(d)],
        ]);

        for (final values in [real.eigenvalues(), complex.eigenvalues()]) {
          expect(
            values.map((value) => value.real / expected),
            contains(closeTo(1, 1e-10)),
            reason: '$values',
          );
        }
      }
    });

    test('The eigenvalues of 2x2 Hermitian matrices are real', () {
      final generator = Generator(2);
      for (var i = 0; i < 1000; ++i) {
        final center = generator.uniform(-2, 2);
        final a = center + generator.uniform(-1e-9, 1e-9);
        final b = generator.complex(1e-9);
        final d = center + generator.uniform(-1e-9, 1e-9);

        final matrix = complexMatrix([
          [Complex.fromReal(a), b],
          [b.conjugate(), Complex.fromReal(d)],
        ]);
        expect(
          matrix.eigenvalues().map((value) => value.imaginary),
          everyElement(equals(0)),
          reason: '$matrix',
        );
      }
    });
  });

  group('Nonlinear equations', () {
    test('Secant: a short step far from the root is not convergence', () {
      // The root is log(5), about 1.609, but the method stops at x = 1 because
      // the slope between the two initial guesses is huge.
      const solver = Secant(function: 'e^x-5', a: 50, b: 1);
      final status = solver.solveWithStatus();

      expect(
        status.converged && status.residual > 1,
        isFalse,
        reason:
            'Converged to ${status.guesses.last}, where |f(x)| is '
            '${status.residual}',
      );
    });

    test('Steffensen: a short step far from the root is not convergence', () {
      // The first method stops at x = 5.7, where e^x-5 is about 290
      const solvers = [
        Steffensen(function: 'e^x-5', x0: 0.65),
        Steffensen(function: 'x^3-x-2', x0: 10000),
      ];

      for (final solver in solvers) {
        final status = solver.solveWithStatus();
        expect(
          status.converged && status.residual > 1,
          isFalse,
          reason:
              '$solver converged to ${status.guesses.last}, where |f(x)| '
              'is ${status.residual}',
        );
      }
    });

    test('Steffensen: x + f(x) is rounded to x near the root', () {
      // The method is about to converge when it throws a NonlinearException
      const line = Steffensen(function: '1e-8*(x-3)', x0: 5);
      expect(line.solve().guesses.last, closeTo(3, 1e-9));

      const parabola = Steffensen(function: '1e-9*(x^2-9)', x0: 5);
      expect(parabola.solve().guesses.last, closeTo(3, 1e-9));

      const doubleRoot = Steffensen(function: '(x-1)^2', x0: 1.5, maxSteps: 60);
      expect(doubleRoot.solve().guesses.last, closeTo(1, 1e-6));
    });
  });

  group('Systems of nonlinear equations', () {
    // The solution is (1, 2) and the Jacobian matrix is diagonal, so it's far
    // from being singular. The equations just have different scales.
    const functions = ['1e11*(x-1)', 'y-2'];
    const variables = ['x', 'y'];
    const initialGuess = [0.0, 0.0];

    final solvers = <NonLinearSystem>[
      NewtonSystem(
        functions: functions,
        variables: variables,
        initialGuess: initialGuess,
      ),
      Broyden(
        functions: functions,
        variables: variables,
        initialGuess: initialGuess,
      ),
      LevenbergMarquardt(
        functions: functions,
        variables: variables,
        initialGuess: initialGuess,
      ),
    ];

    for (final (index, name) in [
      'NewtonSystem',
      'Broyden',
      'LevenbergMarquardt',
    ].indexed) {
      test('$name: equations with different scales', () {
        final result = solvers[index].solve();

        expect(result.converged, isTrue);
        expect(result.solution.first, closeTo(1, 1e-9));
        expect(result.solution.last, closeTo(2, 1e-9));
      });
    }

    test('LevenbergMarquardt: huge values throw the documented exception', () {
      // The QR decomposition throws a MatrixException, which isn't documented
      final solver = LevenbergMarquardt(
        functions: ['x^600'],
        variables: ['x'],
        initialGuess: [2],
      );
      expect(solver.solve, throwsA(isA<NonlinearSystemException>()));
    });
  });

  test('AdaptiveQuadrature: aliasing on oscillating functions', () {
    const a = 2.650027448849494;
    const b = -1.606697109178592;
    final result = const AdaptiveQuadrature(
      function: 'sin(50*x)',
      lowerBound: a,
      upperBound: b,
    ).integrate().result;

    expect(
      result,
      closeTo((math.cos(50 * a) - math.cos(50 * b)) / 50, 1e-9),
    );
  });

  group('Interpolation', () {
    test('NewtonInterpolation: equally spaced nodes far from zero', () {
      // The differences between the x values are only equal up to rounding, so
      // an InterpolationException is thrown.
      const interpolation = NewtonInterpolation(
        nodes: [
          InterpolationNode(x: 1000000.1, y: 1),
          InterpolationNode(x: 1000000.2, y: 2),
          InterpolationNode(x: 1000000.3, y: 3),
        ],
      );
      expect(interpolation.compute(1000000.15), closeTo(1.5, 1e-6));
    });

    test('NewtonInterpolation: unequal nodes far from zero are rejected', () {
      const interpolation = NewtonInterpolation(
        nodes: [
          InterpolationNode(x: 10000000000000000, y: 0),
          InterpolationNode(x: 1e16 + 2, y: 2),
          InterpolationNode(x: 1e16 + 6, y: 6),
        ],
      );
      expect(
        () => interpolation.compute(1e16 + 4),
        throwsA(isA<InterpolationException>()),
      );
    });

    test('PolynomialInterpolation: many nodes with a large or small step', () {
      // y = x / step. The weights underflow (one node per day, in
      // milliseconds) or overflow (one node per nanosecond), giving NaN.
      for (final step in [86400000.0, 1.0e-9]) {
        final interpolation = PolynomialInterpolation(
          nodes: List<InterpolationNode>.generate(
            40,
            (i) => InterpolationNode(x: i * step, y: i.toDouble()),
          ),
        );

        expect(
          interpolation.compute(2.5 * step),
          closeTo(2.5, 1e-6),
          reason: 'The step is $step',
        );
      }
    });

    test('LinearInterpolation: exact value on the second node', () {
      final interpolation = LinearInterpolation(
        nodes: const [
          InterpolationNode(x: 0, y: 10000000000000000),
          InterpolationNode(x: 1, y: 1),
        ],
      );
      expect(interpolation.compute(0), equals(1e16));
      expect(interpolation.compute(1), equals(1));
    });
  });

  group('Ordinary differential equations', () {
    // The first step is estimated without considering the length of the
    // interval, so the solvers reject their own step because it's too short.
    final solvers = <String, AdaptiveOdeSolver Function(String, double)>{
      'BogackiShampine': (equation, end) => BogackiShampine(
        equations: [equation],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: end,
      ),
      'RungeKuttaFehlberg': (equation, end) => RungeKuttaFehlberg(
        equations: [equation],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: end,
      ),
      'DormandPrince': (equation, end) => DormandPrince(
        equations: [equation],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: end,
      ),
      'Rosenbrock23': (equation, end) => Rosenbrock23(
        equations: [equation],
        variables: ['y'],
        initialValues: [0],
        start: 0,
        end: end,
      ),
    };

    for (final MapEntry(key: name, value: build) in solvers.entries) {
      test('$name: long intervals', () {
        // The solution is constant
        final constant = build('0*y', 1000000000).solve();
        expect(constant.values.last.first, equals(0));

        // The solution is 20 * (1 - e^(-t / 1e10))
        final heating = build('1e-10*(20-y)', 100000000000).solve();
        expect(
          heating.values.last.first,
          closeTo(20 * (1 - math.exp(-10)), 1e-3),
        );
      });
    }

    // The solution of the first equation is about cos(t), and the one of the
    // second equation is e^(-t).
    const equations = ['-1e14*(a-cos(t))', '-b'];

    test('Rosenbrock23: very stiff equations', () {
      final solution = Rosenbrock23(
        equations: equations,
        variables: ['a', 'b'],
        initialValues: [1, 1],
        start: 0,
        end: 2,
      ).solve();

      expect(solution.values.last.first, closeTo(math.cos(2), 1e-4));
      expect(solution.values.last.last, closeTo(math.exp(-2), 1e-4));
    });

    test('BackwardEuler: very stiff equations', () {
      final solution = BackwardEuler(
        equations: equations,
        variables: ['a', 'b'],
        initialValues: [1, 1],
        start: 0,
        end: 2,
      ).solve();

      expect(solution.values.last.first, closeTo(math.cos(2), 1e-4));
      expect(solution.values.last.last, closeTo(math.exp(-2), 1e-2));
    });

    test('ShootingMethod: boundary value problem with a large load', () {
      // A beam with both ends fixed, y'''' = q, whose deflection at the center
      // is q / 384. The Jacobian matrix is reported as singular.
      final solution = ShootingMethod(
        equations: ['s', 'm', 'v', '1e6'],
        variables: ['y', 's', 'm', 'v'],
        startValues: [0, 0, null, null],
        endValues: [0, 0, null, null],
        start: 0,
        end: 1,
      ).solve();

      expect(solution.evaluateAt(0.5).first, closeTo(1e6 / 384, 1e-3));
    });
  });

  group('Complex numbers', () {
    test('PolarComplex.compareTo only considers the modulus', () {
      // The modulus is computed again from the angle, so rounding errors make
      // numbers with the same modulus different.
      for (var i = 0; i < 100; ++i) {
        final a = PolarComplex(r: 3, phiRadians: i / 100, phiDegrees: 0);
        const b = PolarComplex(r: 3, phiRadians: 0, phiDegrees: 0);

        expect(a.compareTo(b), equals(0), reason: 'The angle is ${i / 100}');
      }
    });
  });
}
