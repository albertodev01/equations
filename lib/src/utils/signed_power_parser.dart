import 'package:petitparser/petitparser.dart';

/// Returns the parser of the operands of the products and the sums of an
/// expression: an [atom] (a number, a name, a function call or an expression
/// in parentheses) raised to a power, with any number of negations in front.
/// The grammar is
///
/// ```none
/// unary := '-' unary | power
/// power := atom ('^' unary)?
/// ```
///
/// so the power binds more tightly than the negation, as usual in math:
///
///  - `-x^2` is `-(x^2)` and `-2^2` is `-4`;
///  - the exponent can be negative, so `2^-1` is `0.5` and `2^-x^2` is
///    `2^(-(x^2))`;
///  - the power is right-associative, so `2^3^2` is `2^(3^2)`.
///
/// The [power] and [negate] callbacks combine the parsed operands.
Parser<T> signedPowerParser<T>({
  required Parser<T> atom,
  required T Function(T base, T exponent) power,
  required T Function(T value) negate,
}) {
  final unary = undefined<T>();

  final powerParser = seq2(atom, seq2(char('^').trim(), unary).optional()).map2(
    (base, exponent) => exponent == null ? base : power(base, exponent.$2),
  );

  unary.set(
    [
      seq2(char('-').trim(), unary).map2((_, value) => negate(value)),
      powerParser,
    ].toChoiceParser(),
  );

  return unary;
}
