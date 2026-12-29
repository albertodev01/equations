import 'package:equations/equations.dart';

/// {@template algebraic_exception}
/// Exception object thrown by [Algebraic] and [AlgebraicInequalitySolver].
/// {@endtemplate}
class AlgebraicException extends EquationException {
  /// {@macro algebraic_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'AlgebraicException',
      );
}
