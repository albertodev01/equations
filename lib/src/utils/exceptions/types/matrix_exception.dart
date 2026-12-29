import 'package:equations/equations.dart';

/// {@template matrix_exception}
/// Exception object thrown by [Matrix] and [SylvesterMatrix].
/// {@endtemplate}
class MatrixException extends EquationException {
  /// {@macro matrix_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'MatrixException',
      );
}
