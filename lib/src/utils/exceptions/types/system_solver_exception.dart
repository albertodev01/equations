import 'package:equations/equations.dart';

/// {@template system_solver_exception}
/// Exception object thrown by [SystemSolver] and [ComplexSystemSolver], and by
/// the Cholesky decomposition of a [Matrix] that isn't positive-definite.
/// {@endtemplate}
class SystemSolverException extends EquationException {
  /// {@macro system_solver_exception}
  const new(String message)
    : super(
        message: message,
        messagePrefix: 'SystemSolverException',
      );
}
