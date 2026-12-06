import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';

/// The result of [OdeSolver.solve]:
///
///  - `times` contains the values of the independent variable at which the
///    solution has been computed. The first one is [OdeSolver.start] and the
///    last one is [OdeSolver.end];
///  - `values` contains the solution at each time: `values[i]` has a value
///    for each variable (in the same order of [OdeSolver.variables]) at
///    `times[i]`, so it is a list with a single value when there is a single
///    equation. The first item is equal to [OdeSolver.initialValues];
///  - `evaluations` is the number of times the equations have been evaluated
///    (each evaluation computes all the equations at a single point), which
///    measures the cost of the algorithm.
typedef OdeResult = ({
  List<double> times,
  List<List<double>> values,
  int evaluations,
});

/// {@template ode_solver}
/// An abstract class that represents an initial value problem for a single
/// ordinary differential equation (ODE) or for a system of ODEs, which can be
/// solved using various numerical algorithms.
///
/// ## A single equation
///
/// A first-order equation is written as
///
/// ```none
/// y' = f(t, y)    with    y(start) = y0
/// ```
///
/// where `y` is the unknown function of the independent variable `t`. It is
/// solved by giving the right-hand side `f`, the name of the unknown and its
/// initial value. For example, `y' = 2x` with `y(0) = 0`, whose independent
/// variable is `x`:
///
/// ```dart
/// final solver = RungeKutta4(
///   equations: ['2*x'],
///   variables: ['y'],
///   initialValues: [0],
///   start: 0,
///   end: 1,
///   steps: 10,
///   timeVariable: 'x',
/// );
///
/// final (:times, :values, evaluations: _) = solver.solve();
/// print(values.last); // [1.0], the exact solution is y = x^2
/// ```
///
/// ## A system of equations
///
/// A system of `n` first-order equations has the same form, but `y` is a
/// vector of `n` unknown functions and `f` is a vector of `n` expressions: the
/// i-th expression is the derivative of the i-th unknown. For example, the
/// Lotka-Volterra (predator-prey) equations
///
/// ```none
/// x' = x - x*y
/// y' = x*y - y
/// ```
///
/// with `x(0) = 2` and `y(0) = 1` are solved by giving one expression and one
/// initial value per unknown, in the same order:
///
/// ```dart
/// final solver = RungeKutta4(
///   equations: ['x - x*y', 'x*y - y'],
///   variables: ['x', 'y'],
///   initialValues: [2, 1],
///   start: 0,
///   end: 10,
///   steps: 1000,
/// );
///
/// final (:times, :values, evaluations: _) = solver.solve();
/// final (x, y) = (values.last[0], values.last[1]);
/// ```
///
/// A single equation is just a system with `n = 1`, so everything that
/// applies to systems applies to single equations as well.
///
/// ## Higher-order equations
///
/// An equation with higher-order derivatives can always be rewritten as a
/// system of first-order equations. For example, the harmonic oscillator
/// `x'' = -x` becomes a system of two equations with the velocity `v = x'`:
///
/// ```dart
/// // x' = v and v' = -x, with x(0) = 1 and v(0) = 0
/// final solver = RungeKutta4(
///   equations: ['v', '-x'],
///   variables: ['x', 'v'],
///   initialValues: [1, 0],
///   start: 0,
///   end: 1,
///   steps: 100,
/// );
///
/// final (:times, :values, evaluations: _) = solver.solve();
/// // About [0.5403, -0.8415], which is [cos(1), -sin(1)]
/// print(values.last);
/// ```
///
/// ## Syntax and direction
///
/// The equations are parsed by [MultiExpressionParser], so they use its syntax
/// and they can only contain the given variables and the time variable (`t`
/// by default). The product requires the star (*) symbol, so `2x` must be
/// written as `2*x`.
///
/// The solution is computed from [start] to [end]. When [end] is smaller than
/// [start], the equations are integrated backwards in time.
///
/// ## Available solvers
///
/// The [FixedStepOdeSolver] types divide the interval into steps of the same
/// size, chosen by the user:
///
/// - [ExplicitEuler]: Euler's method, of order 1. It's simple but it needs
///   many steps to be accurate;
/// - [Heun]: Heun's method, of order 2;
/// - [MidpointMethod]: the explicit midpoint method, of order 2;
/// - [RungeKutta4]: the classic Runge-Kutta method, of order 4. It's the most
///   common choice among fixed-step methods.
///
/// The [AdaptiveOdeSolver] types choose the size of each step automatically,
/// so that the error of each step satisfies the given tolerances:
///
/// - [BogackiShampine]: an embedded pair of order 3(2), for low accuracy;
/// - [RungeKuttaFehlberg]: an embedded pair of order 4(5);
/// - [DormandPrince]: an embedded pair of order 5(4). It's the recommended
///   method when the step size isn't known in advance.
///
/// All these methods are explicit, so they're meant for non-stiff equations.
/// On stiff equations (whose solutions have components that change on very
/// different time scales), they need very small steps.
/// {@endtemplate}
abstract base class OdeSolver {
  /// {@macro ode_solver}
  ///
  /// Parameters:
  ///   - [equations] are the right-hand sides of the equations: the i-th one
  ///     is the derivative of the i-th variable;
  ///   - [variables] are the names of the unknown functions, which must be as
  ///     many as the equations;
  ///   - [initialValues] contains the value of each variable at [start], in
  ///     the same order of [variables];
  ///   - [start] is the value of the independent variable where the initial
  ///     values are given;
  ///   - [end] is the value of the independent variable where the integration
  ///     stops;
  ///   - [timeVariable] is the name of the independent variable.
  ///
  /// Throws an [OdeException] if:
  ///   - [equations] is empty, or
  ///   - the number of equations is different from the number of variables,
  ///     or
  ///   - an equation cannot be parsed (it is malformed or it contains a name
  ///     that is neither a variable, nor the time variable, nor a constant),
  ///     or
  ///   - the length of [initialValues] is different from the number of
  ///     variables, or it contains NaN or infinite values, or
  ///   - [start] or [end] is NaN or infinite, or
  ///   - [start] is equal to [end].
  ///
  /// Throws an [ExpressionParserException] if the names of the variables or
  /// the name of the time variable are not valid, or if the time variable has
  /// the same name of a variable (see [MultiExpressionParser] for the rules).
  new({
    required List<String> equations,
    required List<String> variables,
    required List<double> initialValues,
    required this.start,
    required this.end,
    this.timeVariable = 't',
  }) : equations = List.unmodifiable(equations),
       variables = List.unmodifiable(variables),
       initialValues = List.unmodifiable(initialValues),
       _parser = MultiExpressionParser(
         variables: [timeVariable, ...variables],
       ) {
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
      if (!_parser.isValidExpression(equation)) {
        throw OdeException(
          "The equation '$equation' cannot be parsed. Make sure that all "
          'operators are supported and that the only variables are '
          "$variables and '$timeVariable'.",
        );
      }
    }

    if (initialValues.length != variables.length) {
      throw OdeException(
        'There must be ${variables.length} initial values (one for each '
        'variable) but there are ${initialValues.length}.',
      );
    }

    if (!initialValues.every((value) => value.isFinite)) {
      throw const OdeException(
        'The initial values must contain only finite values.',
      );
    }

    if (!start.isFinite || !end.isFinite) {
      throw const OdeException('The start and the end must be finite.');
    }

    if (start == end) {
      throw const OdeException('The start and the end must be different.');
    }
  }

  /// The right-hand sides of the equations: the i-th one is the derivative of
  /// the i-th variable. This list cannot be modified.
  final List<String> equations;

  /// The names of the unknown functions, in the same order of [equations] and
  /// [initialValues]. This list cannot be modified.
  final List<String> variables;

  /// The value of each variable at [start], in the same order of [variables].
  /// This list cannot be modified.
  final List<double> initialValues;

  /// The value of the independent variable where the initial values are
  /// given.
  final double start;

  /// The value of the independent variable where the integration stops. It
  /// can be smaller than [start].
  final double end;

  /// The name of the independent variable, which can appear in [equations].
  final String timeVariable;

  /// The parser of the [equations], whose first variable is [timeVariable].
  final MultiExpressionParser _parser;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is OdeSolver) {
      return runtimeType == other.runtimeType &&
          NonLinearSystemUtils.sameItems(equations, other.equations) &&
          NonLinearSystemUtils.sameItems(variables, other.variables) &&
          NonLinearSystemUtils.sameItems(initialValues, other.initialValues) &&
          start == other.start &&
          end == other.end &&
          timeVariable == other.timeVariable;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(equations),
    Object.hashAll(variables),
    Object.hashAll(initialValues),
    start,
    end,
    timeVariable,
  );

  @override
  String toString() =>
      'd(${variables.join(', ')})/d$timeVariable = [${equations.join(', ')}]';

  /// Evaluates the equations when the independent variable is equal to [time]
  /// and the variables are equal to [values] (in the same order of
  /// [variables]). The i-th value of the returned list is the derivative of
  /// the i-th variable.
  ///
  /// Throws an [ExpressionParserException] if the length of [values] is
  /// different from the number of variables.
  List<double> evaluateOn(double time, List<double> values) {
    final point = [time, ...values];

    return equations
        .map((equation) => _parser.evaluateOn(equation, point))
        .toList();
  }

  /// Solves the system from [start] to [end] and returns an [OdeResult].
  OdeResult solve();
}
