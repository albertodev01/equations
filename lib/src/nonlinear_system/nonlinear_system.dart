import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/jacobian.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';

/// The result of [NonLinearSystem.solve]:
///
///  - `solution` is the last point computed by the algorithm;
///  - `guesses` contains the point computed on each step, so the last one is
///    equal to `solution`. When the initial guess already solves the system,
///    it is the only guess;
///  - `residual` is the Euclidean norm of the functions evaluated at
///    `solution`, which is zero at an exact solution;
///  - `converged` is `true` when the algorithm stopped because it reached the
///    required tolerance, or `false` when it stopped because it reached the
///    maximum number of steps.
typedef NonLinearSystemResult = ({
  List<double> solution,
  List<List<double>> guesses,
  double residual,
  bool converged,
});

/// {@template nonlinear_system}
/// An abstract class that represents a system of nonlinear equations, which
/// can be solved using various iterative algorithms. A system of `n` equations
/// in `n` unknowns is written as
///
/// ```none
/// F(x) = 0
/// ```
///
/// where `x` is a vector of `n` values and `F` is a vector of `n` functions.
/// For example, this system of two equations in the `x` and `y` unknowns
///
/// ```none
/// x^2 + y^2 = 4
/// x - y = 0
/// ```
///
/// is solved by writing each equation as a function that must be zero:
///
/// ```dart
/// final system = NewtonSystem(
///   functions: ['x^2 + y^2 - 4', 'x - y'],
///   variables: ['x', 'y'],
///   initialGuess: [1, 1],
/// );
///
/// final (:solution, :converged, residual: _, guesses: _) = system.solve();
/// print(solution); // [1.4142135623730951, 1.4142135623730951]
/// ```
///
/// The functions are parsed by [MultiExpressionParser], so they use its syntax
/// and they can only contain the given variables. The order of the variables
/// is the order of the values in the initial guess and in the solution.
///
/// A system of nonlinear equations may have no solution, one solution or many
/// solutions. The algorithms find (at most) one of them, which depends on the
/// initial guess: a guess close to the solution makes the convergence faster
/// and more reliable.
///
/// ## Available solvers
///
/// - [NewtonSystem]: Newton's method with a line search. It converges
///   quadratically close to a solution;
/// - [Broyden]: a quasi-Newton method with a line search. Its steps are
///   cheaper because it updates an approximation of the Jacobian matrix
///   instead of evaluating it, but it converges superlinearly.
/// {@endtemplate}
abstract base class NonLinearSystem {
  /// {@macro nonlinear_system}
  ///
  /// Parameters:
  ///   - [functions] are the functions `F` such that `F(x) = 0`;
  ///   - [variables] are the names of the unknowns, which must be as many as
  ///     the functions;
  ///   - [initialGuess] contains a value for each variable, in the same order
  ///     of [variables];
  ///   - [tolerance] is the accuracy required by the algorithm;
  ///   - [maxSteps] is the maximum number of steps made by the algorithm.
  ///
  /// Throws a [NonlinearSystemException] if:
  ///   - [functions] is empty, or
  ///   - the number of functions is different from the number of variables,
  ///     or
  ///   - a function cannot be parsed (it is malformed or it contains a name
  ///     that is neither a variable nor a constant), or
  ///   - the length of [initialGuess] is different from the number of
  ///     variables, or it contains NaN or infinite values, or
  ///   - [tolerance] is not positive, or it is NaN or infinite, or
  ///   - [maxSteps] is not positive.
  ///
  /// Throws an [ExpressionParserException] if the variable names are not
  /// valid (see [MultiExpressionParser] for the rules).
  new({
    required List<String> functions,
    required List<String> variables,
    required List<double> initialGuess,
    required this.tolerance,
    required this.maxSteps,
  }) : functions = List.unmodifiable(functions),
       initialGuess = List.unmodifiable(initialGuess),
       _parser = MultiExpressionParser(variables: variables) {
    if (functions.isEmpty) {
      throw const NonlinearSystemException(
        'There must be at least one function.',
      );
    }

    if (functions.length != variables.length) {
      throw NonlinearSystemException(
        'The number of functions (${functions.length}) must be equal to the '
        'number of variables (${variables.length}).',
      );
    }

    for (final function in functions) {
      if (!_parser.isValidExpression(function)) {
        throw NonlinearSystemException(
          "The function '$function' cannot be parsed. Make sure that all "
          'operators are supported and that the only variables are '
          '$variables.',
        );
      }
    }

    if (initialGuess.length != variables.length) {
      throw NonlinearSystemException(
        'The initial guess must have ${variables.length} values (one for each '
        'variable) but it has ${initialGuess.length}.',
      );
    }

    if (!initialGuess.every((value) => value.isFinite)) {
      throw const NonlinearSystemException(
        'The initial guess must contain only finite values.',
      );
    }

    if (!tolerance.isFinite || tolerance <= 0) {
      throw const NonlinearSystemException(
        'The tolerance must be a positive, finite value.',
      );
    }

    if (maxSteps <= 0) {
      throw const NonlinearSystemException(
        'The maximum number of steps must be positive.',
      );
    }
  }

  /// The functions `F` such that `F(x) = 0`. This list cannot be modified.
  final List<String> functions;

  /// The initial guess, with a value for each variable in the same order of
  /// [variables]. This list cannot be modified.
  final List<double> initialGuess;

  /// The accuracy required by the algorithm. How it's used depends on the
  /// algorithm, so check the documentation of each subclass.
  final double tolerance;

  /// The maximum number of steps made by the algorithm.
  final int maxSteps;

  /// The parser of the [functions].
  final MultiExpressionParser _parser;

  /// The names of the variables, in the same order of the values in
  /// [initialGuess] and in the solution. This list cannot be modified.
  List<String> get variables => _parser.variables;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is NonLinearSystem) {
      return runtimeType == other.runtimeType &&
          sameItems(functions, other.functions) &&
          sameItems(variables, other.variables) &&
          sameItems(initialGuess, other.initialGuess) &&
          tolerance == other.tolerance &&
          maxSteps == other.maxSteps;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(functions),
    Object.hashAll(variables),
    Object.hashAll(initialGuess),
    tolerance,
    maxSteps,
  );

  @override
  String toString() => 'F(${variables.join(', ')}) = [${functions.join(', ')}]';

  /// Evaluates the functions at the given [point], which contains a value for
  /// each variable in the same order of [variables]. The i-th value of the
  /// returned list is the value of the i-th function.
  ///
  /// Throws an [ExpressionParserException] if the length of [point] is
  /// different from the number of variables.
  List<double> evaluateOn(List<double> point) =>
      functions.map((function) => _parser.evaluateOn(function, point)).toList();

  /// Evaluates the Jacobian matrix of the functions at the given [point],
  /// which contains a value for each variable in the same order of
  /// [variables]. The entry `(i, j)` of the matrix is the partial derivative
  /// of the i-th function with respect to the j-th variable.
  ///
  /// The partial derivatives are approximated with the central difference
  /// formula, using the same step size of [NonLinear.evaluateDerivativeOn].
  /// The matrix contains NaN or infinite values if the functions can't be
  /// evaluated near [point].
  ///
  /// Throws an [ExpressionParserException] if the length of [point] is
  /// different from the number of variables.
  RealMatrix evaluateJacobianOn(List<double> point) =>
      numericalJacobian(evaluateOn, point);

  /// Solves the system starting from [initialGuess] and returns a
  /// [NonLinearSystemResult].
  NonLinearSystemResult solve();
}
