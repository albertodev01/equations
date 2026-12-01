import 'package:equations/equations.dart';

/// {@template nonlinear_system_exception}
/// Exception object thrown by [NonLinearSystem].
/// {@endtemplate}
class NonlinearSystemException extends EquationException {
  /// {@macro nonlinear_system_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'NonlinearSystemException',
      );
}
