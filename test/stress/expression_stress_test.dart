import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

/// An expression, its value and the precedence of its last operator: 0 for sums
/// and differences, 1 for products and divisions, 2 for negations, 3 for powers
/// and 4 for numbers, functions and parentheses.
typedef _Expression = ({String text, double value, int precedence});

/// Builds a random expression, computing its value without parsing it.
_Expression _expression(Generator generator, int depth, double x) {
  if (depth == 0) {
    final number = generator.integer(1, 500) / 100;
    return switch (generator.integer(0, 3)) {
      0 => (text: 'x', value: x, precedence: 4),
      1 => (text: 'pi', value: math.pi, precedence: 4),
      2 => (text: 'e', value: math.e, precedence: 4),
      _ => (text: '$number', value: number, precedence: 4),
    };
  }

  // Adds the parentheses only when they are needed
  String wrap(_Expression expression, int precedence) =>
      expression.precedence < precedence
      ? '(${expression.text})'
      : expression.text;

  final a = _expression(generator, depth - 1, x);
  final b = _expression(generator, generator.integer(0, depth - 1), x);
  final space = generator.boolean() ? ' ' : '';
  final power = generator.integer(0, 3);

  return switch (generator.integer(0, 7)) {
    0 => (
      text: '${wrap(a, 0)}$space+$space${wrap(b, 1)}',
      value: a.value + b.value,
      precedence: 0,
    ),
    1 => (
      text: '${wrap(a, 0)}$space-$space${wrap(b, 1)}',
      value: a.value - b.value,
      precedence: 0,
    ),
    2 => (
      text: '${wrap(a, 1)}$space*$space${wrap(b, 2)}',
      value: a.value * b.value,
      precedence: 1,
    ),
    3 => (
      text: '${wrap(a, 1)}$space/$space${wrap(b, 2)}',
      value: a.value / b.value,
      precedence: 1,
    ),
    4 => (
      text: '${wrap(a, 4)}^$power',
      value: math.pow(a.value, power).toDouble(),
      precedence: 3,
    ),
    5 => (text: '-${wrap(a, 2)}', value: -a.value, precedence: 2),
    6 => (text: 'sin(${a.text})', value: math.sin(a.value), precedence: 4),
    _ => (text: 'atan(${a.text})', value: math.atan(a.value), precedence: 4),
  };
}

void main() {
  test('Random expressions are evaluated with the right precedence', () {
    final generator = Generator(1);
    final multiParser = MultiExpressionParser(variables: ['x']);

    for (var i = 0; i < 4000; ++i) {
      final x = generator.uniform(-3, 3);
      final expression = _expression(generator, 1 + i % 5, x);
      final matcher = expression.value.isNaN ? isNaN : equals(expression.value);

      expect(
        const ExpressionParser().evaluateOn(expression.text, x),
        matcher,
        reason: '${expression.text} on $x',
      );
      if (i % 10 == 0) {
        expect(
          multiParser.evaluateOn(expression.text, [x]),
          matcher,
          reason: '${expression.text} on $x',
        );
      }
    }
  });

  test('Deeply nested and long expressions', () {
    final nested = '${'(' * 200}x${')' * 200}';
    expect(const ExpressionParser().evaluateOn(nested, 3), equals(3));

    final sum = List<String>.filled(2000, 'x').join('+');
    expect(const ExpressionParser().evaluateOn(sum, 1), equals(2000));
  });

  test('Complex numbers are parsed from their string representation', () {
    final generator = Generator(2);
    for (var i = 0; i < 5000; ++i) {
      final value = Complex(
        generator.anyMagnitude(25),
        i % 4 == 0 ? 0 : generator.anyMagnitude(25),
      );
      expect(Complex.fromString('$value'), equals(value));
    }
  });

  test('Identities of the complex functions', () {
    final generator = Generator(3);

    for (var i = 0; i < 3000; ++i) {
      final z = Complex(
        generator.uniform(-3, 3),
        generator.uniform(-3, 3),
      );
      final w = generator.complex(3);
      final n = generator.integer(1, 6);

      void isClose(Complex actual, Complex expected) => expect(
        (actual - expected).abs() / (1 + expected.abs()),
        lessThan(1e-11),
        reason: 'z = $z, w = $w, n = $n',
      );

      isClose(z.log().exp(), z);
      isClose(z.sqrt() * z.sqrt(), z);
      isClose(z.nthRoot(n).pow(n), z);
      isClose(z / w * w, z);
      isClose(z.powComplex(w), (w * z.log()).exp());
      isClose(z.sinh() + z.cosh(), z.exp());
      isClose(z.tan() * z.cos(), z.sin());
      isClose(z.tanh() * z.cosh(), z.sinh());
      isClose(z.cot() * z.sin(), z.cos());
      isClose(
        (z + w).sin(),
        z.sin() * w.cos() + z.cos() * w.sin(),
      );
    }
  });
}
