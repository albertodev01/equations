import 'package:equations/equations.dart';
import 'package:petitparser/petitparser.dart';

/// The parser of complex numbers in the `a + bi` form, used by
/// [Complex.fromString] and [Complex.tryParse]. These strings are accepted:
///
///  - `2+3i`, `2 + 3i`, `-2.5 - i` (both parts)
///  - `7`, `-7` (only the real part)
///  - `3i`, `-3i`, `i` (only the imaginary part)
///  - `(2 - 3i)` (parentheses around the whole number)
///  - `1/2 + 16/5i` (fractions, where `16/5i` means `(16/5)i`)
///  - `1e+21 - 2i` (scientific notation, with a lowercase `e`)
///
/// These strings are not accepted:
///
///  - `3i + 2` (the real part must come first)
///  - `2 + -3i` (two signs in a row)
///  - `2 i`, `1 / 2` (spaces before the `i` or inside a number)
///  - `2*i`, `1+2i+3` (expressions to be evaluated)
///  - `1/0` (division by zero)
///  - `2+`, `(2 + 3i` (incomplete numbers)
final Parser<Complex> complexParser = _buildParser();

Parser<Complex> _buildParser() {
  final digits = digit().plus().flatten();

  final fraction = seq3(digits, char('/'), digits)
      .map3((a, _, b) => (double.parse(a), double.parse(b)))
      .where((fraction) => fraction.$2 != 0)
      .map((fraction) => fraction.$1 / fraction.$2)
      // The result is NaN when both parts are too large for a double.
      .where((value) => !value.isNaN);

  final decimal = digit()
      .plus()
      .seq(char('.').seq(digit().plus()).optional())
      .seq(char('e').seq(anyOf('+-').optional()).seq(digit().plus()).optional())
      .flatten()
      .map(double.parse);

  final number = [fraction, decimal].toChoiceParser();

  // The coefficient can be omitted, so 'i' is '1i'.
  final imaginary = seq2(
    number.optional(),
    char('i'),
  ).map2((coefficient, _) => coefficient ?? 1);

  final sign = anyOf('+-').trim();
  final onlyImaginary = seq2(
    sign.optional(),
    imaginary,
  ).map2((sign, value) => Complex.fromImaginary(_applySign(sign, value)));

  final realAndImaginary =
      seq3(
        sign.optional(),
        number,
        seq2(sign, imaginary).map2(_applySign).optional(),
      ).map3(
        (sign, real, imaginary) => Complex(
          _applySign(sign, real),
          imaginary ?? 0,
        ),
      );

  final body = [
    onlyImaginary,
    realAndImaginary,
  ].toChoiceParser();

  return [
    body.skip(before: char('(').trim(), after: char(')').trim()),
    body.trim(),
  ].toChoiceParser().end();
}

double _applySign(String? sign, double value) => sign == '-' ? -value : value;
