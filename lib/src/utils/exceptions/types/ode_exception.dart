import 'package:equations/equations.dart';

/// {@template ode_exception}
/// Exception object thrown by [OdeSolver].
/// {@endtemplate}
class OdeException extends EquationException {
  /// {@macro ode_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'OdeException',
      );
}
