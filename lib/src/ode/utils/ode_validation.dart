import 'package:equations/equations.dart';

/// Throws an [OdeException] if [equations] is empty, if it doesn't contain
/// one equation for each of the [variables], or if an equation can't be
/// parsed by [parser] (whose variables are [timeVariable] and [variables]).
void checkOdeEquations({
  required MultiExpressionParser parser,
  required List<String> equations,
  required List<String> variables,
  required String timeVariable,
}) {
  if (equations.isEmpty) {
    throw const OdeException('There must be at least one equation.');
  }

  if (equations.length != variables.length) {
    throw OdeException(
      'The number of equations (${equations.length}) must be equal to the '
      'number of variables (${variables.length}).',
    );
  }

  for (final equation in equations) {
    if (!parser.isValidExpression(equation)) {
      throw OdeException(
        "The equation '$equation' cannot be parsed. Make sure that all "
        'operators are supported and that the only variables are '
        "$variables and '$timeVariable'.",
      );
    }
  }
}

/// Throws an [OdeException] if [start] or [end] is NaN or infinite, or if
/// they are equal.
void checkOdeInterval({required double start, required double end}) {
  if (!start.isFinite || !end.isFinite) {
    throw const OdeException('The start and the end must be finite.');
  }

  if (start == end) {
    throw const OdeException('The start and the end must be different.');
  }
}
