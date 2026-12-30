import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

/// Whether [x] belongs to one of the [solutions] of an inequality.
bool _contains(List<AlgebraicInequalitySolution> solutions, double x) =>
    solutions.any(
      (solution) => switch (solution) {
        AlgebraicInequalityInterval(:final start, :final end) =>
          x > start && x < end,
        AlgebraicInequalitySmallerThan(:final value) => x < value,
        AlgebraicInequalityGreaterThan(:final value) => x > value,
        AlgebraicInequalityAllRealNumbers() => true,
      },
    );

void main() {
  group('Roots of random polynomials', () {
    void verifyRoots(List<Complex> coefficients) {
      final roots = Algebraic.from(coefficients).solutions();
      expect(
        vietaError(coefficients, roots),
        lessThan(1e-11),
        reason: '$coefficients has the roots $roots',
      );
    }

    for (var degree = 1; degree <= 8; ++degree) {
      test('Degree $degree, real coefficients', () {
        final generator = Generator(degree);
        for (var i = 0; i < 500; ++i) {
          verifyRoots(
            List<Complex>.generate(
              degree + 1,
              (_) => Complex.fromReal(generator.uniform(-10, 10)),
            ),
          );
        }
      });

      test('Degree $degree, complex coefficients', () {
        final generator = Generator(100 + degree);
        for (var i = 0; i < 500; ++i) {
          verifyRoots(
            List<Complex>.generate(degree + 1, (_) => generator.complex(10)),
          );
        }
      });

      test('Degree $degree, coefficients from 1e-8 to 1e8', () {
        final generator = Generator(200 + degree);
        for (var i = 0; i < 500; ++i) {
          verifyRoots(
            List<Complex>.generate(
              degree + 1,
              (_) => Complex.fromReal(generator.anyMagnitude(8)),
            ),
          );
        }
      });
    }

    test('Degrees from 2 to 4, coefficients from 1e-30 to 1e30', () {
      final generator = Generator(300);
      for (var i = 0; i < 3000; ++i) {
        verifyRoots(
          List<Complex>.generate(
            3 + i % 3,
            (_) => Complex.fromReal(generator.anyMagnitude(30)),
          ),
        );
      }
    });

    test('Degrees from 2 to 4, repeated integer roots', () {
      final generator = Generator(301);
      for (var i = 0; i < 3000; ++i) {
        final roots = List<double>.generate(
          2 + i % 3,
          (_) => generator.integer(-3, 3).toDouble(),
        );
        verifyRoots(
          coefficientsOf(
            roots,
            lead: 2,
          ).map(Complex.fromReal).toList(growable: false),
        );
      }
    });
  });

  test('Discriminant: product of the squared differences of the roots', () {
    final generator = Generator(400);
    for (var i = 0; i < 1500; ++i) {
      final degree = 2 + i % 5;
      final lead = generator.integer(1, 3).toDouble();
      final roots = List<double>.generate(
        degree,
        (_) => generator.integer(-3, 3).toDouble(),
      );

      var expected = math.pow(lead, 2 * degree - 2).toDouble();
      for (var j = 0; j < degree; ++j) {
        for (var k = 0; k < j; ++k) {
          expected *= (roots[j] - roots[k]) * (roots[j] - roots[k]);
        }
      }

      // The error is relative to the largest discriminant with these roots
      final scale =
          math.pow(lead, 2 * degree - 2) *
          math.pow(6, degree * (degree - 1) / 2);
      final actual = Algebraic.fromReal(
        coefficientsOf(roots, lead: lead),
      ).discriminant();
      expect(
        (actual - Complex.fromReal(expected)).abs() / scale,
        lessThan(1e-11),
        reason: 'The roots are $roots and the leading coefficient is $lead',
      );
    }
  });

  test('Operators, division and factorization', () {
    final generator = Generator(500);
    Algebraic polynomial(int degree) => Algebraic.from([
      Complex.fromReal(generator.integer(1, 9).toDouble()),
      ...List<Complex>.generate(
        degree,
        (_) => Complex(
          generator.integer(-9, 9).toDouble(),
          generator.integer(-2, 2).toDouble(),
        ),
      ),
    ]);

    for (var i = 0; i < 2000; ++i) {
      final p = polynomial(generator.integer(0, 7));
      final q = polynomial(generator.integer(0, 4));
      final x = generator.complex(1);
      final px = p.evaluateOn(x);
      final qx = q.evaluateOn(x);
      final reason = 'p = $p, q = $q, x = $x';

      expect(((p + q).evaluateOn(x) - (px + qx)).abs(), lessThan(1e-11));
      expect(((p - q).evaluateOn(x) - (px - qx)).abs(), lessThan(1e-11));
      expect(
        ((p * q).evaluateOn(x) - px * qx).abs(),
        lessThan(1e-9),
        reason: reason,
      );

      final (:quotient, :remainder) = p / q;
      final rebuilt = quotient.evaluateOn(x) * qx + remainder.evaluateOn(x);
      expect(
        (rebuilt - px).abs() / (1 + largestModulus(quotient.coefficients)),
        lessThan(1e-10),
        reason: reason,
      );
      expect(
        remainder.coefficients.length,
        lessThan(math.max(2, q.coefficients.length)),
        reason: reason,
      );

      final factors = p.factor().fold<Complex>(
        const Complex.fromReal(1),
        (product, factor) => product * factor.evaluateOn(x),
      );
      expect((factors - px).abs(), lessThan(1e-9), reason: reason);
    }
  });

  test('Integral and derivative are consistent', () {
    final generator = Generator(501);
    for (var i = 0; i < 1000; ++i) {
      final polynomial = Algebraic.fromReal([
        1,
        ...List<double>.generate(1 + i % 6, (_) => generator.uniform(-5, 5)),
      ]);
      final a = generator.uniform(-2, 2);
      final b = generator.uniform(-2, 2);

      final integral = polynomial.derivative().evaluateIntegralOn(a, b);
      final difference =
          polynomial.realEvaluateOn(b) - polynomial.realEvaluateOn(a);
      expect(
        (integral - difference).abs(),
        lessThan(1e-10),
        reason: '$polynomial on [$a, $b]',
      );
    }
  });

  test('Inequalities agree with the sign of the polynomial', () {
    final generator = Generator(600);
    for (var i = 0; i < 2000; ++i) {
      final coefficients = coefficientsOf(
        List<double>.generate(
          i % 7,
          (_) => generator.integer(-4, 4).toDouble(),
        ),
        lead: generator.boolean() ? 2 : -1,
      );
      final polynomial = Algebraic.fromReal(coefficients);

      for (final type in AlgebraicInequalityType.values) {
        final solutions = polynomial.solveInequality(inequalityType: type);
        final isLess =
            type == AlgebraicInequalityType.lessThan ||
            type == AlgebraicInequalityType.lessThanOrEqualTo;

        for (var x = -5.5; x <= 5.5; ++x) {
          final value = polynomial.realEvaluateOn(x).real;
          expect(
            _contains(solutions, x),
            equals(isLess ? value < 0 : value > 0),
            reason: '$polynomial, $type, x = $x: $solutions',
          );
        }
      }
    }
  });
}
