import 'package:equations/equations.dart';

/// {@template expression_parser_exception}
/// Exception object thrown by [ExpressionParser] and [MultiExpressionParser].
/// {@endtemplate}
class ExpressionParserException extends EquationException {
  /// {@macro expression_parser_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'ExpressionParserException',
      );
}
