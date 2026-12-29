import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/utils/signed_power_parser.dart';
import 'package:petitparser/petitparser.dart';

/// A parsed expression: a function that evaluates the expression when the
/// variables are equal to [values]. The value of the i-th variable is at index
/// `i` of [values].
typedef _Evaluator = double Function(List<double> values);

/// {@template multi_expression_parser}
/// Parses mathematical expressions with real numbers and one or more variables.
/// The variable names are given to the constructor and their order defines the
/// order of the values in the evaluation point. For example:
///
/// ```dart
/// final parser = MultiExpressionParser(variables: ['x', 'y', 'z']);
///
/// // x = 1, y = 2, z = 3
/// print(parser.evaluateOn('x^2 + y^2 + z^2', [1, 2, 3])); // 14.0
/// print(parser.evaluateOn('x*y - z', [1, 2, 3])); // -1.0
/// ```
///
/// A variable name starts with a letter, which can be followed by letters,
/// digits or underscores (for example `x`, `y2`, `x_10` or `alpha`). Variable
/// names are case-sensitive and they cannot be equal to the name of a constant
/// or a function supported by the parser.
///
/// The expression syntax is the same as the one of [ExpressionParser]: the
/// operators, the functions, the constants and their precedence are identical.
/// Here's a list of all the operators supported by the parser:
///
///   - + (sum)
///   - - (difference and negation)
///   - * (product)
///   - / (division)
///   - ^ (power)
///   - sqrt(a) (square root of `a`)
///   - abs(a) (absolute value of `a`)
///   - sin(a) (sine of `a`)
///   - cos(a) (cosine of `a`)
///   - tan(a) (tangent of `a`)
///   - log(a) or ln(a) (natural logarithm of `a`)
///   - acos(a) (arc cosine of `a`)
///   - asin(a) (arc sine of `a`)
///   - atan(a) (arc tangent of `a`)
///   - csc(a) (cosecant of `a`)
///   - sec(a) (secant of `a`)
///
/// Operators are applied in this order, from the highest to the lowest
/// precedence:
///
///   1. parentheses and functions (`sqrt(...)`, `sin(...)`, ...)
///   2. power (`^`), which is right-associative: `2^3^2` is `2^(3^2)`
///   3. negation (`-`)
///   4. product (`*` or implicit) and division (`/`), from left to right
///   5. sum (`+`) and difference (`-`), from left to right
///
/// As usual in math, the power binds more tightly than the negation, so
/// `-x^2` is evaluated as `-(x^2)`. The exponent can be negative, as in
/// `2^-x`, which is `2^(-x)`.
///
/// The product symbol can be omitted before a name, a function or an opening
/// parenthesis: `2x`, `2sin(x)`, `2(x + 1)` and `(x + 1)(x - 1)` are all valid.
/// The implicit product is the same as the explicit one, precedence included:
///
///   - `1/2x` is `(1/2)*x`, exactly like `1/2*x`
///   - `2x^2` is `2*(x^2)`
///   - `e^2x` is `(e^2)*x`: write `e^(2x)` to have the product in the exponent
///
/// A number cannot be on the right of an implicit product, so `x2`, `2 3` and
/// `(x)2` are not valid.
///
/// Numbers can use the scientific notation, with a lowercase `e` and no spaces:
/// `1.5e3` is `1500` and `2e-3` is `0.002`. Write `2*e - 3` if `e` is Euler's
/// number. A decimal number must have a digit before the point, so `.5` is not
/// valid, and the name of a function must be immediately followed by the
/// opening parenthesis, so `sin (x)` is not valid.
///
/// This parser is also able to recognize some constants:
///
///  - pi (pi, the ratio of the circumference to the diameter)
///  - e (Euler's number)
///  - sqrt2 (the square root of 2)
///  - sqrt3 (the square root of 3)
///  - G (Gauss's constant, 1 / agm(1, sqrt(2)))
///
/// Names are always read as a whole: with the variables `x1` and `x10`, the
/// expression `x10 - x1` subtracts `x1` from `x10`. A name that is neither a
/// variable nor a constant makes the expression invalid. For this reason, the
/// implicit product of two names needs a space: with the variables `x` and `y`,
/// `x y` is `x*y` but `xy` is not valid, and `x(y + 1)` is `x*(y + 1)`.
/// {@endtemplate}
final class MultiExpressionParser {
  /// {@macro multi_expression_parser}
  ///
  /// The [variables] list contains the names of the variables that can appear
  /// in the expressions. The order matters: the i-th value of the evaluation
  /// point given to [evaluateOn] is the value of the i-th variable.
  ///
  /// Throws an [ExpressionParserException] if:
  ///   - [variables] is empty, or
  ///   - a variable name is not valid (it doesn't start with a letter, or it
  ///     contains characters other than letters, digits or underscores), or
  ///   - a variable name is equal to a constant or a function name, or
  ///   - a variable name appears more than once.
  new({required List<String> variables})
    : variables = List.unmodifiable(variables),
      _indices = variables.asMap().map(
        (index, name) => MapEntry(name, index),
      ) {
    if (variables.isEmpty) {
      throw const ExpressionParserException(
        'There must be at least one variable.',
      );
    }

    for (final name in variables) {
      if (!_validName.hasMatch(name)) {
        throw ExpressionParserException(
          "The variable name '$name' is not valid. It must start with a "
          'letter, which can be followed by letters, digits or underscores.',
        );
      }

      if (_constants.containsKey(name) || _functions.containsKey(name)) {
        throw ExpressionParserException(
          "The variable name '$name' is reserved because it's the name of a "
          'constant or a function.',
        );
      }
    }

    if (_indices.length != variables.length) {
      throw const ExpressionParserException(
        'The variable names must be unique.',
      );
    }
  }

  /// The names of the variables, in the same order as the values given to
  /// [evaluateOn]. This list cannot be modified.
  final List<String> variables;

  /// Maps each variable name to its index in [variables].
  final Map<String, int> _indices;

  /// Gauss's constant.
  static const _g = 0.8346268416740732;

  /// Square root of 3.
  static const _sqrt3 = 1.7320508075688772;

  /// The maximum number of parsed expressions kept in [_cache].
  static const _cacheSize = 64;

  /// The valid variable names: a letter followed by letters, digits or
  /// underscores. This is the same sequence of characters that the parser
  /// reads as a single name.
  static final _validName = RegExp(r'^[a-zA-Z]\w*$');

  /// The constants recognized by the parser.
  static const _constants = <String, double>{
    'e': math.e,
    'pi': math.pi,
    'sqrt2': math.sqrt2,
    'sqrt3': _sqrt3,
    'G': _g,
  };

  /// The functions recognized by the parser. The name of each function must
  /// be followed by an opening parenthesis.
  static final _functions = <String, double Function(double)>{
    'sqrt': math.sqrt,
    'abs': (value) => value.abs(),
    'sin': math.sin,
    'cos': math.cos,
    'tan': math.tan,
    'log': math.log,
    'ln': math.log,
    'acos': math.acos,
    'asin': math.asin,
    'atan': math.atan,
    'csc': (value) => 1 / math.sin(value),
    'sec': (value) => 1 / math.cos(value),
  };

  /// The most recently parsed expressions, mapped to their evaluators. This
  /// avoids parsing the same expression again when it's evaluated at many
  /// points (for example, by iterative solvers). Entries are kept in
  /// least-recently-used order, and the oldest one is removed when the cache
  /// is full.
  final _cache = <String, _Evaluator>{};

  /// The parser of the expressions. It depends on [variables], so each
  /// instance has its own parser, which is built the first time it's needed.
  late final Parser<_Evaluator> _parser = _buildParser();

  /// Returns the evaluator of [expression], or `null` if [expression] cannot
  /// be parsed. Valid expressions are added to [_cache].
  _Evaluator? _tryEvaluatorOf(String expression) {
    final cached = _cache.remove(expression);

    if (cached != null) {
      // Re-inserting the entry marks it as the most recently used one.
      _cache[expression] = cached;
      return cached;
    }

    final result = _parser.parse(expression);
    if (result is! Success<_Evaluator>) {
      return null;
    }

    if (_cache.length >= _cacheSize) {
      _cache.remove(_cache.keys.first);
    }

    return _cache[expression] = result.value;
  }

  /// Builds the parser of the expressions.
  Parser<_Evaluator> _buildParser() {
    final builder = ExpressionBuilder<_Evaluator>();

    // The functions and the parentheses, whose argument is a whole expression.
    // They're tried before the names, so that 'sqrt(' is never read as a
    // name.
    final wrappers = [
      ..._functions.entries.map(
        (entry) => builder.loopback
            .skip(
              before: string('${entry.key}(').trim(),
              after: char(')').trim(),
            )
            .map<_Evaluator>(
              (a) =>
                  (values) => entry.value(a(values)),
            ),
      ),
      builder.loopback.skip(before: char('(').trim(), after: char(')').trim()),
    ];

    // This parser recognizes real numbers. The number is converted once, when
    // the expression is parsed, rather than every time the expression is
    // evaluated. Numbers are always parsed as 'double' so that products and
    // powers of integers don't overflow.
    final number = digit()
        .plus()
        .seq(char('.').seq(digit().plus()).optional())
        .seq(
          char('e').seq(anyOf('+-').optional()).seq(digit().plus()).optional(),
        )
        .flatten()
        .trim()
        .map<_Evaluator>((value) {
          final number = double.parse(value);
          return (_) => number;
        });

    // This parser recognizes variables and constants. The whole name is read
    // before checking it, so a name is never split in two parts (for example,
    // 'x10' is never read as 'x1' followed by '0').
    final name = seq2(letter(), word().star())
        .flatten()
        .trim()
        .where(
          (name) => _indices.containsKey(name) || _constants.containsKey(name),
          message: 'variable or constant expected',
        )
        .map<_Evaluator>((name) {
          final index = _indices[name];

          if (index != null) {
            return (values) => values[index];
          }

          final constant = _constants[name]!;
          return (_) => constant;
        });

    // The negations and the powers, where the power binds more tightly
    builder.primitive(
      signedPowerParser<_Evaluator>(
        atom: [...wrappers, number, name].toChoiceParser(),
        power: (a, b) =>
            (values) => math.pow(a(values), b(values)).toDouble(),
        negate: (a) =>
            (values) => -a(values),
      ),
    );

    builder.group()
      ..left(
        char('*').trim(),
        (a, _, b) =>
            (values) => a(values) * b(values),
      )
      ..left(
        char('/').trim(),
        (a, _, b) =>
            (values) => a(values) / b(values),
      )
      // The implicit product, as in '2x'. This operator doesn't consume any
      // character: it only checks that a name, a function or a parenthesis
      // follows. Numbers and signs are left out, so that 'x2' is not valid
      // and 'x -1' is still a difference.
      ..left(
        [letter(), char('(')].toChoiceParser().and(),
        (a, _, b) =>
            (values) => a(values) * b(values),
      );
    builder.group()
      ..left(
        char('+').trim(),
        (a, _, b) =>
            (values) => a(values) + b(values),
      )
      ..left(
        char('-').trim(),
        (a, _, b) =>
            (values) => a(values) - b(values),
      );

    // Build the parser
    return builder.build().end();
  }

  /// Evaluates the mathematical [expression] at the given [point]. The i-th
  /// value of [point] is the value of the i-th variable in [variables]. For
  /// example:
  ///
  /// ```dart
  /// final parser = MultiExpressionParser(variables: ['x', 'y']);
  ///
  /// print(parser.evaluateOn('x - 2*y', [5, 1])); // 3.0
  /// ```
  ///
  /// The expression doesn't have to contain all the variables.
  ///
  /// Throws an [ExpressionParserException] if:
  ///   - the length of [point] is different from the number of variables, or
  ///   - [expression] is malformed or it contains a name that is neither a
  ///     variable nor a constant.
  double evaluateOn(String expression, List<double> point) {
    if (point.length != variables.length) {
      throw ExpressionParserException(
        'The evaluation point must have ${variables.length} values (one for '
        'each variable) but it has ${point.length}.',
      );
    }

    final evaluator = _tryEvaluatorOf(expression);
    if (evaluator == null) {
      throw ExpressionParserException(
        'The given expression cannot be parsed! Make sure that all operators '
        'are supported and that the only variables are $variables.',
      );
    }

    return evaluator(point);
  }

  /// Determines whether [expression] is a valid expression for this parser,
  /// meaning that it can be evaluated with [evaluateOn]. For example, with the
  /// `x` and `y` variables:
  ///
  ///   - `"x*y + 2"` // Good
  ///   - `"sin(x) - y^2"` // Good
  ///   - `"10 + 8"` // Good
  ///   - `"x*z"` // Bad, 'z' is not a variable
  ///   - `"3x - y"` // Good, same as `"3*x - y"`
  ///   - `"xy"` // Bad, 'xy' is read as a single name
  ///
  /// A valid expression is cached, so evaluating it later with [evaluateOn]
  /// doesn't parse it again.
  bool isValidExpression(String expression) =>
      _tryEvaluatorOf(expression) != null;
}
