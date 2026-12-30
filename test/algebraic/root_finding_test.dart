import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

/// The difference between 1 and the next representable double.
const _epsilon = 2.220446049250313e-16;

List<Complex> _fromRoots(
  List<Complex> roots, [
  Complex a = const Complex.fromReal(1),
]) => roots.fold<List<Complex>>([a], (coefficients, root) {
  final product = List<Complex>.filled(
    coefficients.length + 1,
    const Complex.zero(),
  );
  for (var i = 0; i < coefficients.length; ++i) {
    product[i] += coefficients[i];
    product[i + 1] -= coefficients[i] * root;
  }
  return product;
});

List<Complex> _fromRealRoots(List<double> roots, [double a = 1]) =>
    _fromRoots(roots.map(Complex.fromReal).toList(), Complex.fromReal(a));

/// The componentwise backward error of the root [z] of [polynomial]:
/// `|P(z)| / sum(|a_k| * |z|^k)`. It's the smallest relative change of the
/// coefficients that makes [z] an exact root.
double _backwardError(Algebraic polynomial, Complex z) {
  var size = 0.0;
  for (final c in polynomial.coefficients) {
    size = size * z.abs() + c.abs();
  }

  return size == 0 ? 0 : polynomial.evaluateOn(z).abs() / size;
}

/// Expects every root of [polynomial] to have a backward error that is at
/// most the rounding error of evaluating the polynomial (`2n` units of
/// roundoff).
void _expectBackwardStable(Algebraic polynomial) {
  final n = polynomial.coefficients.length - 1;

  for (final root in polynomial.solutions()) {
    expect(
      _backwardError(polynomial, root),
      lessThanOrEqualTo(2 * n * _epsilon),
      reason: 'Root $root of ${polynomial.coefficients}',
    );
  }
}

/// Expects [actual] and [expected] to contain the same values (in any order),
/// with an error of at most [tolerance] relative to each expected value (or
/// exactly 0 when the expected value is 0).
void _expectRoots(
  List<Complex> actual,
  List<Complex> expected, {
  double tolerance = 1.0e-14,
}) {
  expect(actual.length, equals(expected.length));

  final remaining = [...actual];
  for (final value in expected) {
    var closest = 0;
    for (var i = 1; i < remaining.length; ++i) {
      if ((remaining[i] - value).abs() < (remaining[closest] - value).abs()) {
        closest = i;
      }
    }

    expect(
      (remaining.removeAt(closest) - value).abs(),
      lessThanOrEqualTo(tolerance * value.abs()),
      reason: 'Root $value',
    );
  }
}

/// The `n`-th roots of `value`, a positive real number.
List<Complex> _rootsOf(int n, double value) => List.generate(
  n,
  (k) => Complex.fromPolar(
    r: math.pow(value, 1 / n).toDouble(),
    theta: 2 * math.pi * k / n,
  ),
);

/// The Chebyshev polynomial `T_n`, from the recurrence
/// `T_(k+1) = 2x * T_k - T_(k-1)` (the coefficients are exact integers).
List<double> _chebyshev(int n) {
  var previous = <double>[1];
  var current = <double>[1, 0];

  for (var k = 1; k < n; ++k) {
    final shifted = [...current.map((c) => 2 * c), 0.0];
    final padded = [
      ...List<double>.filled(shifted.length - previous.length, 0),
      ...previous,
    ];
    previous = current;
    current = List.generate(shifted.length, (i) => shifted[i] - padded[i]);
  }

  return current;
}

/// Random roots with magnitudes between 1e-3 and 1e3, where about 40% of the
/// roots are complex conjugate pairs.
List<Complex> _randomRealRoots(int n, math.Random random) {
  double magnitude() =>
      math.pow(10, random.nextDouble() * 6 - 3) * (random.nextBool() ? 1 : -1);

  final roots = <Complex>[];
  while (roots.length < n) {
    if (n - roots.length >= 2 && random.nextDouble() < 0.4) {
      final root = Complex(magnitude(), magnitude().abs());
      roots.addAll([root, root.conjugate()]);
    } else {
      roots.add(Complex.fromReal(magnitude()));
    }
  }

  return roots;
}

void main() {
  group('GenericAlgebraic', () {
    test('Roots much smaller than 1 (x^6 - 1e-60)', () {
      final polynomial = Algebraic.fromReal([1, 0, 0, 0, 0, 0, -1.0e-60]);
      _expectRoots(polynomial.solutions(), _rootsOf(6, 1.0e-60));
    });

    test('Zero roots are exact (x^3 (x - 1)(x - 2)(x - 3))', () {
      final polynomial = Algebraic.fromReal([1, -6, 11, -6, 0, 0, 0]);
      final solutions = polynomial.solutions();

      expect(
        solutions.where((root) => root == const Complex.zero()),
        hasLength(3),
      );
      _expectRoots(
        solutions,
        [0, 0, 0, 1, 2, 3].map((r) => Complex.fromReal(r.toDouble())).toList(),
      );
    });

    test('x^5 has five zero roots', () {
      expect(
        Algebraic.fromReal([1, 0, 0, 0, 0, 0]).solutions(),
        equals(List<Complex>.filled(5, const Complex.zero())),
      );
    });

    test('Zero roots with custom initial guesses', () {
      final polynomial = GenericAlgebraic.realEquation(
        coefficients: [1, 0, 0, 0, -1, 0],
        initialGuess: const [
          Complex.zero(),
          Complex(1.1, 0.1),
          Complex(-0.6, 1),
          Complex(-0.6, -1),
          Complex(0.1, -0.1),
        ],
      );

      // The guess with the smallest magnitude is not used
      _expectRoots(polynomial.solutions(), [
        const Complex.zero(),
        ..._rootsOf(4, 1),
      ]);
    });

    test('Roots with very different magnitudes (10^-k, k = 0, ..., 6)', () {
      final roots = List.generate(7, (k) => math.pow(10, -k).toDouble());

      _expectRoots(
        Algebraic.from(_fromRealRoots(roots)).solutions(),
        roots.map(Complex.fromReal).toList(),
        tolerance: 1.0e-13,
      );
    });

    test('Roots between 1e-10 and 1e-5', () {
      final roots = List.generate(6, (k) => math.pow(10, -5 - k).toDouble());

      _expectRoots(
        Algebraic.from(_fromRealRoots(roots)).solutions(),
        roots.map(Complex.fromReal).toList(),
        tolerance: 1.0e-13,
      );
    });

    test('Scaled coefficients (10^100 and 10^-100 times x^5 - 1)', () {
      for (final scale in [1.0e100, 1.0e-100]) {
        _expectRoots(
          Algebraic.fromReal([scale, 0, 0, 0, 0, -scale]).solutions(),
          _rootsOf(5, 1),
        );
      }
    });

    test('Roots of unity (x^16 - 1)', () {
      _expectRoots(
        Algebraic.fromReal([1, ...List.filled(15, 0), -1]).solutions(),
        _rootsOf(16, 1),
      );
    });

    test('Chebyshev polynomial T_20', () {
      final roots = List.generate(
        20,
        (k) => Complex.fromReal(math.cos((2 * k + 1) * math.pi / 40)),
      );

      // numpy.roots is off by up to 1.2e-11
      _expectRoots(
        Algebraic.fromReal(_chebyshev(20)).solutions(),
        roots,
        tolerance: 1.0e-10,
      );
    });

    test('Wilkinson polynomial (n = 10)', () {
      final roots = List.generate(10, (k) => k + 1.0);
      final solutions = Algebraic.from(_fromRealRoots(roots)).solutions();

      _expectRoots(
        solutions,
        roots.map(Complex.fromReal).toList(),
        tolerance: 1.0e-9,
      );
      expect(solutions.every((root) => root.imaginary == 0), isTrue);
    });

    test('Multiple roots: (x - 1)^5 and x * (2x - 1)^19', () {
      // A root of multiplicity m can only be computed with an accuracy of
      // about eps^(1/m), because of the rounding errors
      _expectRoots(
        Algebraic.from(_fromRealRoots(List.filled(5, 1))).solutions(),
        List.filled(5, const Complex.fromReal(1)),
        tolerance: 1.0e-3,
      );
      _expectRoots(
        Algebraic.from(
          _fromRealRoots([0, ...List.filled(19, 0.5)], math.pow(2, 19) * 1.0),
        ).solutions(),
        [const Complex.zero(), ...List.filled(19, const Complex.fromReal(0.5))],
        tolerance: 1.0e-1,
      );
    });

    test('A real root next to a close pair of complex roots', () {
      _expectRoots(
        Algebraic.from(
          _fromRoots(const [
            Complex.fromReal(1),
            Complex(1, 1.0e-3),
            Complex(1, -1.0e-3),
            Complex.fromReal(2),
            Complex.fromReal(3),
          ]),
        ).solutions(),
        const [
          Complex.fromReal(1),
          Complex(1, 1.0e-3),
          Complex(1, -1.0e-3),
          Complex.fromReal(2),
          Complex.fromReal(3),
        ],
        tolerance: 1.0e-8,
      );
    });

    test('Random polynomials are solved with a small backward error', () {
      final random = math.Random(1234);

      for (var degree = 5; degree <= 12; ++degree) {
        for (var k = 0; k < 10; ++k) {
          _expectBackwardStable(
            Algebraic.from(_fromRoots(_randomRealRoots(degree, random))),
          );
          _expectBackwardStable(
            Algebraic.from(
              List.generate(
                degree + 1,
                (_) => Complex(
                  random.nextDouble() * 2 - 1,
                  random.nextDouble() * 2 - 1,
                ),
              ),
            ),
          );
        }
      }
    });
  });

  group('Closed-form formulas', () {
    test('x^2 + 10^300 x + 1 (h^2 overflows)', () {
      _expectRoots(Algebraic.fromReal([1, 1.0e300, 1]).solutions(), const [
        Complex.fromReal(-1.0e300),
        Complex.fromReal(-1.0e-300),
      ]);
    });

    test('Cubic with roots 1e-6, 1 and 1e6', () {
      _expectRoots(
        Algebraic.from(_fromRealRoots([1.0e-6, 1, 1.0e6])).solutions(),
        const [
          Complex.fromReal(1.0e-6),
          Complex.fromReal(1),
          Complex.fromReal(1000000),
        ],
      );
    });

    test('Cubic with roots -1e3, 1e-3 and 1', () {
      _expectRoots(
        Algebraic.from(_fromRealRoots([-1.0e3, 1.0e-3, 1])).solutions(),
        const [
          Complex.fromReal(-1000),
          Complex.fromReal(1.0e-3),
          Complex.fromReal(1),
        ],
      );
    });

    test('x^3 + x + 1e-15', () {
      _expectRoots(Algebraic.fromReal([1, 0, 1, 1.0e-15]).solutions(), const [
        Complex.fromReal(-1.0e-15),
        Complex(5.0e-16, 1),
        Complex(5.0e-16, -1),
      ]);
    });

    test('Cubics with very large or very small coefficients', () {
      for (final scale in [1.0e100, 1.0e-100]) {
        _expectRoots(
          Algebraic.fromReal([
            scale,
            -6 * scale,
            11 * scale,
            -6 * scale,
          ]).solutions(),
          const [
            Complex.fromReal(1),
            Complex.fromReal(2),
            Complex.fromReal(3),
          ],
        );
      }
    });

    test('Quartic with roots 1e-3, 1, 1e3 and 1e6', () {
      _expectRoots(
        Algebraic.from(_fromRealRoots([1.0e-3, 1, 1.0e3, 1.0e6])).solutions(),
        const [
          Complex.fromReal(1.0e-3),
          Complex.fromReal(1),
          Complex.fromReal(1000),
          Complex.fromReal(1000000),
        ],
      );
    });

    test('Quartic with roots 1, -1, 1e-8 and 1e8', () {
      _expectRoots(
        Algebraic.from(_fromRealRoots([1, -1, 1.0e-8, 1.0e8])).solutions(),
        const [
          Complex.fromReal(1),
          Complex.fromReal(-1),
          Complex.fromReal(1.0e-8),
          Complex.fromReal(100000000),
        ],
      );
    });

    test('Quartic with two double roots (1e5 and 1e-5)', () {
      _expectRoots(
        Algebraic.from(_fromRealRoots([1.0e5, 1.0e5, 1.0e-5, 1.0e-5]))
            .solutions(),
        const [
          Complex.fromReal(100000),
          Complex.fromReal(100000),
          Complex.fromReal(1.0e-5),
          Complex.fromReal(1.0e-5),
        ],
        tolerance: 1.0e-7,
      );
    });

    // The expected roots of the following tests were computed with 120 digits,
    // independently of this package
    test('Cubic with a dominant x^2 term and small real roots', () {
      const expected = [
        Complex.fromReal(-1000000000000),
        Complex.fromReal(-0.0010005001249999926),
        Complex.fromReal(0.0009995001249999916),
      ];

      _expectRoots(
        Algebraic.fromReal([1.0e-6, 1.0e6, 1, -1]).solutions(),
        expected,
      );
      // The same equation, multiplied by 1e6
      _expectRoots(
        Algebraic.fromReal([1, 1.0e12, 1.0e6, -1.0e6]).solutions(),
        expected,
      );
    });

    test('Cubic with a dominant x^2 term and small complex roots', () {
      _expectRoots(
        Algebraic.fromReal([1.0e-6, 1.0e6, 1, 1]).solutions(),
        const [
          Complex.fromReal(-1000000000000),
          Complex(-4.999999999995e-7, 0.0009999998749999923),
          Complex(-4.999999999995e-7, -0.0009999998749999923),
        ],
      );
    });

    test('Quartic with a dominant x^3 term and small roots', () {
      _expectRoots(
        Algebraic.fromReal([1.0e-8, 1.0e6, 1, 0, -1]).solutions(),
        const [
          Complex.fromReal(-100000000000000),
          Complex(-0.005000333338888765, 0.008660254028221669),
          Complex(-0.005000333338888765, -0.008660254028221669),
          Complex.fromReal(0.009999666677777531),
        ],
      );
    });

    test('Quartic with coefficients between 1e-9 and 1e7', () {
      _expectRoots(
        Algebraic.fromReal([
          1.4066338501464276e-9,
          -16236269.734238692,
          19.7498618208237,
          7.903048831900494e-8,
          -0.00017828680370346648,
        ]).solutions(),
        const [
          Complex.fromReal(11542641130489310),
          Complex.fromReal(-0.00022186363913709583),
          Complex(0.00011154002151838297, 0.0001924893994461723),
          Complex(0.00011154002151838297, -0.0001924893994461723),
        ],
      );
    });

    test('Zero roots of a cubic are exact', () {
      // x(x + 2)(x + 4)
      _expectRoots(Algebraic.fromReal([1, 6, 8, 0]).solutions(), const [
        Complex.zero(),
        Complex.fromReal(-2),
        Complex.fromReal(-4),
      ]);
      // x(x - 2i)(x + 2i)
      _expectRoots(Algebraic.fromReal([1, 0, 4, 0]).solutions(), const [
        Complex.zero(),
        Complex(0, 2),
        Complex(0, -2),
      ]);
      // x^2 (x + 3)
      _expectRoots(Algebraic.fromReal([1, 3, 0, 0]).solutions(), const [
        Complex.zero(),
        Complex.zero(),
        Complex.fromReal(-3),
      ]);
    });

    test('Exact multiple roots stay exact', () {
      expect(
        Algebraic.fromReal([1, -3, 3, -1]).solutions(),
        equals(List.filled(3, const Complex.fromReal(1))),
      );
      expect(
        Algebraic.fromReal([1, -4, 6, -4, 1]).solutions(),
        equals(List.filled(4, const Complex.fromReal(1))),
      );
    });

    test('Random polynomials are solved with a small backward error', () {
      final random = math.Random(4321);

      for (var degree = 2; degree <= 4; ++degree) {
        for (var k = 0; k < 100; ++k) {
          _expectBackwardStable(
            Algebraic.from(_fromRoots(_randomRealRoots(degree, random))),
          );
          _expectBackwardStable(
            Algebraic.from(
              _fromRoots(
                List.generate(
                  degree,
                  (_) => Complex(
                    random.nextDouble() * 2 - 1,
                    random.nextDouble() * 2 - 1,
                  ),
                ),
                Complex(random.nextDouble() + 0.5, random.nextDouble() - 0.5),
              ),
            ),
          );
        }
      }
    });

    test('Random coefficients between 1e-10 and 1e10', () {
      final random = math.Random(5678);
      double coefficient() =>
          math.pow(10, random.nextDouble() * 20 - 10) *
          (random.nextBool() ? 1 : -1);

      for (var degree = 2; degree <= 4; ++degree) {
        for (var k = 0; k < 200; ++k) {
          _expectBackwardStable(
            Algebraic.fromReal(List.generate(degree + 1, (_) => coefficient())),
          );
          _expectBackwardStable(
            Algebraic.from(
              List.generate(
                degree + 1,
                (_) => Complex(coefficient(), coefficient()),
              ),
            ),
          );
        }
      }
    });
  });
}
