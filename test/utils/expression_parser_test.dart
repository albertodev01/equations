import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';

void main() {
  group('ExpressionParser', () {
    test('Smoke test', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('5*3-4'), equals(11));
      expect(parser.evaluate('3/8 + 2^3'), equals(8.375));
      expect(
        parser.evaluate('-11+3/4-5*1-3/7'),
        const MoreOrLessEquals(-15.678571428, precision: 1.0e-9),
      );

      expect(
        parser.evaluate('pi'),
        const MoreOrLessEquals(3.1415926535, precision: 1.0e-10),
      );
      expect(
        parser.evaluate('e'),
        const MoreOrLessEquals(2.7182818284, precision: 1.0e-10),
      );
      expect(
        parser.evaluate('G'),
        const MoreOrLessEquals(0.8346268416740732, precision: 1.0e-15),
      );
      expect(
        parser.evaluate('sqrt2'),
        const MoreOrLessEquals(1.41421356237, precision: 1.0e-10),
      );
      expect(parser.evaluate('sqrt3'), equals(math.sqrt(3)));
    });

    test('Products and powers of integers do not overflow', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('10^20'), equals(1.0e20));
      expect(parser.evaluate('3000000000*4000000000'), equals(1.2e19));
      expect(parser.evaluateOn('x*10^19', 2), equals(2.0e19));
    });

    test('The power binds more tightly than the negation', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('-2^2'), equals(-4));
      expect(parser.evaluate('(-2)^2'), equals(4));
      expect(parser.evaluate('-(2^2)'), equals(-4));
      expect(parser.evaluate('0 - 2^2'), equals(-4));
      expect(parser.evaluateOn('-x^2', 3), equals(-9));
      expect(parser.evaluateOn('-e^x', 0), equals(-1));
      expect(parser.evaluateOn('1 - -x^2', 3), equals(10));
      expect(parser.evaluateOn('--x^2', 3), equals(9));
      expect(parser.evaluateOn('2*-x^2', 3), equals(-18));
    });

    test('The exponent can be negative', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('2^-1'), equals(0.5));
      expect(parser.evaluate('-2^-1'), equals(-0.5));
      expect(parser.evaluateOn('2^-x^2', 2), equals(1 / 16));
    });

    test('The power is right-associative', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('2^3^2'), equals(512));
      expect(parser.evaluate('2^-3^2'), equals(math.pow(2, -9)));
    });

    test('Implicit multiplication', () {
      const parser = ExpressionParser();

      // Each expression must be the same as the one with explicit products
      const expressions = {
        '2x': '2*x',
        '2 x': '2*x',
        '0.5x': '0.5*x',
        '-2x': '-2*x',
        '2e^(-x^2)': '2*e^(-x^2)',
        '3x^2 + 5x - 1': '3*x^2 + 5*x - 1',
        '2pi x': '2*pi*x',
        '2(x + 1)': '2*(x + 1)',
        '(x + 1)(x - 1)': '(x + 1)*(x - 1)',
        '(x + 1) (x - 1)': '(x + 1)*(x - 1)',
        'x(x + 1)': 'x*(x + 1)',
        '(x + 1)x': '(x + 1)*x',
        '2sin(x)': '2*sin(x)',
        'xsin(x)': 'x*sin(x)',
        'sin(x)cos(x)': 'sin(x)*cos(x)',
        'sin(2x)': 'sin(2*x)',
        'sqrt(4)x': 'sqrt(4)*x',
        'sqrt2x': 'sqrt2*x',
        'xx': 'x*x',
        '2x*3x': '2*x*3*x',
      };

      for (final MapEntry(key: implicit, value: explicit)
          in expressions.entries) {
        for (final x in [-1.5, 0.0, 0.75, 3.0]) {
          expect(
            parser.evaluateOn(implicit, x),
            equals(parser.evaluateOn(explicit, x)),
            reason: '$implicit at x = $x',
          );
        }
      }
    });

    test('Implicit and explicit products have the same precedence', () {
      const parser = ExpressionParser();

      expect(parser.evaluateOn('1/2x', 4), equals(2));
      expect(parser.evaluateOn('1/(2x)', 4), equals(0.125));
      expect(parser.evaluateOn('6/2(x + 1)', 2), equals(9));
      expect(parser.evaluateOn('2x^2', 3), equals(18));
      expect(parser.evaluateOn('-2x^2', 3), equals(-18));
      expect(parser.evaluateOn('2^3x', 3), equals(24));
      expect(parser.evaluateOn('2^(3x)', 2), equals(64));
      expect(parser.evaluateOn('2^-1x', 4), equals(2));
      expect(parser.evaluateOn('(x)(x)^2', 3), equals(27));
    });

    test('A sign after an operand is never an implicit product', () {
      const parser = ExpressionParser();

      expect(parser.evaluateOn('x -1', 3), equals(2));
      expect(parser.evaluateOn('2 -x', 3), equals(-1));
      expect(parser.evaluateOn('(x) -(x)', 3), equals(0));
      expect(parser.evaluateOn('2x -1', 3), equals(5));
    });

    test('Invalid implicit products', () {
      const invalid = [
        'x2',
        'x 2',
        '2 3',
        '(x)2',
        '(2)(3)4',
        'pi2',
        'sin x',
        'sqrt 2',
        'exp(x)',
        '2y',
        '2x+',
        '2**x',
        '2(x',
        '2x)',
        '2()',
      ];

      for (final expression in invalid) {
        expect(expression.isRealFunction, isFalse, reason: expression);
      }
    });

    test('Scientific notation', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('2e3'), equals(2000));
      expect(parser.evaluate('2e+3'), equals(2000));
      expect(parser.evaluate('2e-3'), equals(0.002));
      expect(parser.evaluate('1.5e3 + 1'), equals(1501));
      expect(parser.evaluate('-1e2^2'), equals(-10000));
      expect(parser.evaluateOn('1e-7*x', 3), equals(1e-7 * 3));
      expect(parser.evaluateOn('1e-7x', 3), equals(1e-7 * 3));

      // Numbers converted to strings by Dart are parsed back
      for (final value in [1e-7, 1.5e21, 1.2345e-10, 5e-324, 0.1]) {
        expect(parser.evaluate('$value'), equals(value));
      }

      // Here 'e' is Euler's number
      expect(parser.evaluate('2e'), equals(2 * math.e));
      expect(parser.evaluate('2*e-3'), equals(2 * math.e - 3));
      expect(parser.evaluate('2e - 3'), equals(2 * math.e - 3));
      expect(parser.evaluate('2e^3'), equals(2 * math.pow(math.e, 3)));
      expect(parser.evaluateOn('2e-x', 3), equals(2 * math.e - 3));

      for (final expression in ['2e3.5', '2E3', 'e3', '2e3e4', '.5e3']) {
        expect(expression.isRealFunction, isFalse, reason: expression);
      }
    });

    test(
      'Exception thrown when evaluate has x variable in the string.',
      () {
        const parser = ExpressionParser();

        expect(
          () => parser.evaluate('5*x*3-4'),
          throwsA(isA<ExpressionParserException>()),
        );
        expect(
          () => parser.evaluate('x-3'),
          throwsA(isA<ExpressionParserException>()),
        );
      },
    );

    test('Smoke test - functions', () {
      const parser = ExpressionParser();

      expect(
        parser.evaluate('sqrt(49)'),
        equals(7),
      );
      expect(
        parser.evaluate('abs(-8)'),
        equals(8),
      );
      expect(
        parser.evaluate('abs(8)'),
        equals(8),
      );
      expect(
        parser.evaluate('sin(pi)'),
        const MoreOrLessEquals(0, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('cos(pi)'),
        const MoreOrLessEquals(-1, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('tan(pi/4)'),
        const MoreOrLessEquals(1, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('sec(pi)'),
        const MoreOrLessEquals(-1, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('csc(pi/2)'),
        const MoreOrLessEquals(1, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('tan(pi/4)'),
        const MoreOrLessEquals(1, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('asin(1)'),
        const MoreOrLessEquals(math.pi / 2, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('acos(1)'),
        const MoreOrLessEquals(0, precision: 1.0e-1),
      );
      expect(
        parser.evaluate('atan(pi)'),
        const MoreOrLessEquals(1.2626, precision: 1.0e-4),
      );
    });

    test('ln is the same as log', () {
      const parser = ExpressionParser();

      expect(parser.evaluate('ln(1)'), equals(0));
      expect(parser.evaluate('ln(e)'), equals(1));
      expect(parser.evaluate('ln(10)'), equals(math.log(10)));
      expect(parser.evaluate('ln(0)'), equals(double.negativeInfinity));
      expect(parser.evaluate('ln(-1)'), isNaN);

      const expressions = {
        'ln(x)': 'log(x)',
        'ln(x)^2 - 1': 'log(x)^2 - 1',
        '2ln(x)': '2*log(x)',
        'xln(x)': 'x*log(x)',
        'ln(ln(x + 3))': 'log(log(x + 3))',
      };

      for (final MapEntry(key: ln, value: log) in expressions.entries) {
        for (final x in [0.5, 1.0, 4.0]) {
          expect(
            parser.evaluateOn(ln, x),
            equals(parser.evaluateOn(log, x)),
            reason: '$ln at x = $x',
          );
        }
      }

      for (final expression in ['ln', 'ln x', 'ln()', 'Ln(x)']) {
        expect(expression.isRealFunction, isFalse, reason: expression);
      }
    });

    test(
      'Smoke test - x variable',
      () {
        const parser = ExpressionParser();

        expect(parser.evaluateOn('6*x + 4', 3), equals(22));
        expect(parser.evaluateOn('sqrt(x) - 3', 81), equals(6));
      },
    );

    test(
      'Smoke test - x variable even if not present',
      () {
        expect(const ExpressionParser().evaluateOn('6*3 + 4', 0), equals(22));
      },
    );

    test('String extension method works correctly.', () {
      expect('6*3 + 4'.isRealFunction, isTrue);
      expect('6*3 + 4'.isNumericalExpression, isTrue);
      expect('e*x - pi'.isRealFunction, isTrue);
      expect('e - pi'.isNumericalExpression, isTrue);
      expect('3*e*x/2'.isRealFunction, isTrue);
      expect('1+2+3'.isRealFunction, isTrue);
      expect('cos(pi) - 18 * 6'.isNumericalExpression, isTrue);
      expect('0'.isNumericalExpression, isTrue);
      expect('e^(2 + pi)'.isNumericalExpression, isTrue);
      expect('2x+6'.isRealFunction, isTrue);
      expect('2pi'.isNumericalExpression, isTrue);
      expect('2x'.isNumericalExpression, isFalse);
      expect('x2+6'.isRealFunction, isFalse);
      expect(''.isRealFunction, isFalse);
      expect('x'.isNumericalExpression, isFalse);
      expect('2+x'.isNumericalExpression, isFalse);
      expect(''.isNumericalExpression, isFalse);
      expect('sqrt(x'.isRealFunction, isFalse);
    });

    test('Validity checks agree with evaluation', () {
      const parser = ExpressionParser();
      for (var i = 0; i < 2; ++i) {
        expect('x^2 + abs(x)'.isRealFunction, isTrue);
        expect(parser.evaluateOn('x^2 + abs(x)', -3), equals(12));
        expect('2*x+'.isRealFunction, isFalse);
        expect(
          () => parser.evaluateOn('2*x+', 1),
          throwsA(isA<ExpressionParserException>()),
        );
      }
    });

    test('Evaluates correctly more expressions than the cache size', () {
      const parser = ExpressionParser();
      final expressions = List<String>.generate(200, (i) => 'x+$i');

      for (final (i, expression) in expressions.indexed) {
        expect(parser.evaluateOn(expression, 1), equals(i + 1));
      }

      // Evaluating the same expressions again, in reverse order, still works
      for (final (i, expression) in expressions.indexed.toList().reversed) {
        expect(parser.evaluateOn(expression, 2), equals(i + 2));
      }
    });

    test('Invalid expressions throw on every evaluation', () {
      const parser = ExpressionParser();

      for (var i = 0; i < 3; ++i) {
        expect(
          () => parser.evaluateOn('x2', 1),
          throwsA(isA<ExpressionParserException>()),
        );
        expect(
          () => parser.evaluate('x+1'),
          throwsA(isA<ExpressionParserException>()),
        );
      }
    });
  });
}
