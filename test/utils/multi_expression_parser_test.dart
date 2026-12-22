import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../double_approximation_matcher.dart';

void main() {
  group('MultiExpressionParser', () {
    test('Smoke test', () {
      final parser = MultiExpressionParser(variables: ['x', 'y', 'z']);

      expect(parser.evaluateOn('x^2 + y^2 + z^2', [1, 2, 3]), equals(14));
      expect(parser.evaluateOn('x*y - z', [1, 2, 3]), equals(-1));
      expect(parser.evaluateOn('x + y^2', [1, 2, 3]), equals(5));
      expect(parser.evaluateOn('(x + y) / z', [1, 2, 3]), equals(1));
      expect(parser.evaluateOn('z - y - x', [1, 2, 3]), equals(0));
      expect(parser.evaluateOn('  x  *   y ', [4, 5, 6]), equals(20));
    });

    test('The expression does not have to contain all the variables', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(parser.evaluateOn('x*3', [2, 100]), equals(6));
      expect(parser.evaluateOn('y - 1', [2, 100]), equals(99));
      expect(parser.evaluateOn('5 + 3 * (4^2)', [2, 100]), equals(53));
    });

    test('The order of the variables defines the order of the values', () {
      final xy = MultiExpressionParser(variables: ['x', 'y']);
      final yx = MultiExpressionParser(variables: ['y', 'x']);

      expect(xy.evaluateOn('x - y', [10, 4]), equals(6));
      expect(yx.evaluateOn('x - y', [10, 4]), equals(-6));
    });

    test('Constants', () {
      final parser = MultiExpressionParser(variables: ['x']);

      expect(parser.evaluateOn('pi', [0]), equals(math.pi));
      expect(parser.evaluateOn('e', [0]), equals(math.e));
      expect(parser.evaluateOn('G', [0]), equals(0.8346268416740732));
      expect(parser.evaluateOn('sqrt2', [0]), equals(math.sqrt2));
      expect(parser.evaluateOn('sqrt3', [0]), equals(math.sqrt(3)));
      expect(parser.evaluateOn('2*pi*x', [0.5]), equals(math.pi));
    });

    test('Products and powers of integers do not overflow', () {
      final parser = MultiExpressionParser(variables: ['x']);

      expect(parser.evaluateOn('10^20', [0]), equals(1.0e20));
      expect(parser.evaluateOn('3000000000*4000000000', [0]), equals(1.2e19));
      expect(parser.evaluateOn('x*10^19', [2]), equals(2.0e19));
    });

    test('The power binds more tightly than the negation', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(parser.evaluateOn('-x^2', [3, 0]), equals(-9));
      expect(parser.evaluateOn('(-x)^2', [3, 0]), equals(9));
      expect(parser.evaluateOn('-(x^2)', [3, 0]), equals(-9));
      expect(parser.evaluateOn('0 - x^2', [3, 0]), equals(-9));
      expect(parser.evaluateOn('-e^x', [0, 0]), equals(-1));
      expect(
        parser.evaluateOn('-sin(x)^2', [1, 0]),
        equals(-math.pow(math.sin(1), 2)),
      );
      expect(parser.evaluateOn('y - -x^2', [3, 1]), equals(10));
      expect(parser.evaluateOn('--x^2', [3, 0]), equals(9));
      expect(parser.evaluateOn('2*-x^2', [3, 0]), equals(-18));
      expect(parser.evaluateOn('-x^2*y', [3, 2]), equals(-18));
    });

    test('The exponent can be negative', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(parser.evaluateOn('2^-x', [1, 0]), equals(0.5));
      expect(parser.evaluateOn('2^-x^2', [2, 0]), equals(1 / 16));
      expect(parser.evaluateOn('-2^-x', [1, 0]), equals(-0.5));
      expect(parser.evaluateOn('x^-y*x', [2, 1]), equals(1));
    });

    test('The power is right-associative', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(parser.evaluateOn('x^y^x', [2, 3]), equals(512));
      expect(parser.evaluateOn('x^-y^x', [2, 3]), equals(math.pow(2, -9)));
    });

    test('Agrees with ExpressionParser on functions of x only', () {
      const single = ExpressionParser();
      final multi = MultiExpressionParser(variables: ['x']);

      const expressions = [
        'sqrt(x)',
        'abs(x - 1)',
        'sin(x)',
        'cos(x)',
        'tan(x)',
        'log(x)',
        'ln(x)',
        'acos(x / 2)',
        'asin(x / 2)',
        'atan(x)',
        'csc(x)',
        'sec(x)',
        '-x^2 + 3*x - 6',
        '2^x^2 / (x + 1)',
        'sqrt(abs(sin(x) - cos(x))) * e^x',
        'x*pi - G + sqrt2 / sqrt3',
      ];
      const points = [0.25, 0.5, 1.0, 1.75];

      for (final expression in expressions) {
        for (final point in points) {
          expect(
            multi.evaluateOn(expression, [point]),
            equals(single.evaluateOn(expression, point)),
            reason: '$expression at x = $point',
          );
        }
      }
    });

    test('Names are always read as a whole', () {
      final indexed = MultiExpressionParser(variables: ['x1', 'x2', 'x10']);
      expect(indexed.evaluateOn('x10 - x1', [1, 2, 10]), equals(9));
      expect(indexed.evaluateOn('x1*x2*x10', [1, 2, 10]), equals(20));
      expect(indexed.isValidExpression('x3'), isFalse);
      expect(indexed.isValidExpression('x'), isFalse);

      // Variables that are a prefix of a function or a constant
      final s = MultiExpressionParser(variables: ['s', 'p', 'ex']);
      expect(s.evaluateOn('sin(s)', [1, 0, 0]), equals(math.sin(1)));
      expect(s.evaluateOn('pi*p', [0, 2, 0]), equals(2 * math.pi));
      expect(s.evaluateOn('e*ex', [0, 0, 2]), equals(2 * math.e));
      expect(s.evaluateOn('sqrt(s)*p', [4, 3, 0]), equals(6));

      // Longer names, digits and underscores
      final greek = MultiExpressionParser(variables: ['alpha', 'beta_2', 'Y']);
      expect(greek.evaluateOn('alpha + beta_2 * Y', [1, 2, 3]), equals(7));
      expect(greek.isValidExpression('y'), isFalse);
    });

    test('Implicit multiplication', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      // Each expression must be the same as the one with explicit products
      const expressions = {
        '3x - y': '3*x - y',
        'x y': 'x*y',
        '2x y': '2*x*y',
        'x(y + 1)': 'x*(y + 1)',
        '(x + y)(x - y)': '(x + y)*(x - y)',
        '(x + y)x': '(x + y)*x',
        'x sin(y)': 'x*sin(y)',
        '2sin(x)cos(y)': '2*sin(x)*cos(y)',
        '2e^(-x^2)': '2*e^(-x^2)',
        '2pi x': '2*pi*x',
        '1/2x': '(1/2)*x',
        'x/2y': '(x/2)*y',
        '2x^2y': '2*x^2*y',
        '-2x^2': '-(2*x^2)',
        'x -y': 'x - y',
      };

      for (final MapEntry(key: implicit, value: explicit)
          in expressions.entries) {
        expect(
          parser.evaluateOn(implicit, [3, 5]),
          equals(parser.evaluateOn(explicit, [3, 5])),
          reason: implicit,
        );
      }
    });

    test('Implicit products do not split the names', () {
      final parser = MultiExpressionParser(variables: ['x', 'x1', 'xy', 'e3']);

      expect(parser.evaluateOn('2x1', [1, 10, 100, 0]), equals(20));
      expect(parser.evaluateOn('2xy', [1, 10, 100, 0]), equals(200));
      expect(parser.evaluateOn('x x1 xy', [2, 10, 100, 0]), equals(2000));

      // The scientific notation has the precedence over the 'e3' variable
      expect(parser.evaluateOn('2e3', [0, 0, 0, 7]), equals(2000));
      expect(parser.evaluateOn('2 e3', [0, 0, 0, 7]), equals(14));
      expect(parser.evaluateOn('2*e3', [0, 0, 0, 7]), equals(14));
    });

    test('Scientific notation', () {
      final parser = MultiExpressionParser(variables: ['x']);

      expect(parser.evaluateOn('2e3', [0]), equals(2000));
      expect(parser.evaluateOn('2.5e+3', [0]), equals(2500));
      expect(parser.evaluateOn('1e-7*x', [3]), equals(1e-7 * 3));
      expect(parser.evaluateOn('2e - 3', [0]), equals(2 * math.e - 3));
      expect(parser.isValidExpression('2e3.5'), isFalse);
    });

    test('Invalid expressions', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      const invalid = [
        '',
        'x + z',
        'x3 - y',
        'x 3',
        '(x)3',
        '2 3',
        'xy',
        '2xy',
        'xsin(y)',
        'sin x',
        '(x + y',
        'x + y)',
        'x +',
        'foo(x)',
        'x..y',
      ];

      for (final expression in invalid) {
        expect(
          parser.isValidExpression(expression),
          isFalse,
          reason: expression,
        );
        expect(
          () => parser.evaluateOn(expression, [1, 2]),
          throwsA(isA<ExpressionParserException>()),
          reason: expression,
        );
      }
    });

    test('Validity checks agree with evaluation', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(parser.isValidExpression('x*y + 2'), isTrue);
      expect(parser.isValidExpression('sin(x) - y^2'), isTrue);
      expect(parser.isValidExpression('10 + 8'), isTrue);

      // The first call caches the expression, the second one uses the cache
      expect(parser.evaluateOn('x*y + 2', [3, 4]), equals(14));
      expect(parser.evaluateOn('x*y + 2', [3, 4]), equals(14));
    });

    test('The evaluation point must have one value per variable', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(
        () => parser.evaluateOn('x + y', [1]),
        throwsA(isA<ExpressionParserException>()),
      );
      expect(
        () => parser.evaluateOn('x + y', [1, 2, 3]),
        throwsA(isA<ExpressionParserException>()),
      );
      expect(
        () => parser.evaluateOn('x + y', []),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('The variables list must not be empty', () {
      expect(
        () => MultiExpressionParser(variables: []),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('Variable names must be valid', () {
      const invalid = ['', '1x', '_x', 'x y', 'x-y', ' x', 'x ', 'x.y', 'x!'];

      for (final name in invalid) {
        expect(
          () => MultiExpressionParser(variables: ['a', name]),
          throwsA(isA<ExpressionParserException>()),
          reason: "'$name'",
        );
      }
    });

    test('Variable names cannot be constants or functions', () {
      const reserved = [
        'e',
        'pi',
        'sqrt2',
        'sqrt3',
        'G',
        'sqrt',
        'abs',
        'sin',
        'cos',
        'tan',
        'log',
        'ln',
        'acos',
        'asin',
        'atan',
        'csc',
        'sec',
      ];

      for (final name in reserved) {
        expect(
          () => MultiExpressionParser(variables: ['x', name]),
          throwsA(isA<ExpressionParserException>()),
          reason: name,
        );
      }

      // Names are case-sensitive, so these are valid
      final parser = MultiExpressionParser(variables: ['E', 'Pi', 'g', 'Sin']);
      expect(parser.evaluateOn('E + Pi + g + Sin', [1, 2, 3, 4]), equals(10));
    });

    test('Variable names must be unique', () {
      expect(
        () => MultiExpressionParser(variables: ['x', 'y', 'x']),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('The variables list cannot be modified', () {
      final names = ['x', 'y'];
      final parser = MultiExpressionParser(variables: names);

      // Changing the original list doesn't affect the parser
      names[0] = 'z';
      expect(parser.variables, orderedEquals(['x', 'y']));
      expect(parser.evaluateOn('x - y', [5, 1]), equals(4));

      expect(() => parser.variables.add('w'), throwsUnsupportedError);
    });

    test('Evaluates correctly more expressions than the cache size', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      // The cache holds 64 expressions, so the first ones are removed and then
      // parsed again in the second round.
      for (var round = 0; round < 2; round++) {
        for (var i = 0; i < 100; i++) {
          expect(
            parser.evaluateOn('x*$i + y', [2, 1]),
            equals(2 * i + 1),
          );
        }
      }
    });

    test('Invalid expressions throw on every evaluation', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      for (var i = 0; i < 3; i++) {
        expect(
          () => parser.evaluateOn('x + z', [1, 2]),
          throwsA(isA<ExpressionParserException>()),
        );
      }
    });

    test('Each instance only knows its own variables', () {
      final xy = MultiExpressionParser(variables: ['x', 'y']);
      final uv = MultiExpressionParser(variables: ['u', 'v']);

      expect(xy.evaluateOn('x + y', [1, 2]), equals(3));
      expect(uv.isValidExpression('x + y'), isFalse);
      expect(uv.evaluateOn('u * v', [3, 4]), equals(12));
      expect(xy.isValidExpression('u * v'), isFalse);
    });

    test('Results are approximated correctly', () {
      final parser = MultiExpressionParser(variables: ['x', 'y']);

      expect(
        parser.evaluateOn('sin(x)^2 + cos(y)^2', [1.3, 1.3]),
        const MoreOrLessEquals(1),
      );
    });
  });
}
