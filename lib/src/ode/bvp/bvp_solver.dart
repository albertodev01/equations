import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';
import 'package:equations/src/ode/utils/ode_validation.dart';

/// {@template bvp_solver}
/// An abstract class that represents a boundary value problem for a system of
/// ordinary differential equations (ODEs), which can be solved using various
/// numerical algorithms.
///
/// The equations have the same form of an initial value problem (see
/// [OdeSolver])
///
/// ```none
/// y' = f(t, y)
/// ```
///
/// but the conditions are split between the two ends of the interval: some
/// variables have a known value at [start], and some others have a known
/// value at [end]. For example, the deflection of a beam or the temperature
/// along a rod are given at both ends.
///
/// ## Boundary conditions
///
/// The boundary conditions are given by [startValues] and [endValues], which
/// contain a value for each variable (in the same order of [variables]): a
/// number is the value of the variable at that end, while `null` means that
/// the value is unknown. There must be one condition for each variable, so
/// the number of known values in both lists must be equal to the number of
/// variables. For example, `y'' = -y` with `y(0) = 0` and `y(pi/2) = 1`,
/// whose solution is `y = sin(t)`, becomes a system of two equations with
/// `v = y'`:
///
/// ```dart
/// final solution = ShootingMethod(
///   equations: ['v', '-y'],
///   variables: ['y', 'v'],
///   startValues: [0, null], // y(0) = 0, v(0) is unknown
///   endValues: [1, null], // y(pi/2) = 1, v(pi/2) is unknown
///   start: 0,
///   end: math.pi / 2,
/// ).solve();
///
/// print(solution.values.first); // About [0, 1]: v(0) = y'(0) = 1
/// print(solution.evaluateAt(1)); // About [0.8415, 0.5403], sin(1) and cos(1)
/// ```
///
/// A condition on a derivative, such as `y'(0) = 1`, is a condition on the
/// variable that represents it (`v` in the example). A variable can have a
/// known value at both ends, as long as another one has no known value at
/// either end.
///
/// ## The solution
///
/// The [solve] method returns an [OdeSolution], the solution of the initial
/// value problem whose initial values satisfy all the boundary conditions.
/// Its first values contain the unknown values at [start], and its
/// [OdeSolution.evaluateAt] method interpolates the solution at any time from
/// [start] to [end].
///
/// A boundary value problem may have no solution, a single solution or many
/// solutions, even when it looks well posed: for example, `y'' = -y` with
/// `y(0) = 0` and `y(pi) = 0` is solved by `y = c * sin(t)` for any `c`.
///
/// ## Syntax
///
/// The equations are parsed by [MultiExpressionParser], with the same rules
/// of [OdeSolver]: they can only contain the given variables and the time
/// variable (`t` by default), and the product requires the star (*) symbol.
///
/// ## Available solvers
///
/// - [ShootingMethod]: guesses the unknown values at [start], solves the
///   initial value problem and corrects the guesses with Newton's method
///   until the values at [end] satisfy the boundary conditions.
/// {@endtemplate}
abstract base class BvpSolver {
  /// {@macro bvp_solver}
  ///
  /// Parameters:
  ///   - [equations] are the right-hand sides of the equations: the i-th one
  ///     is the derivative of the i-th variable;
  ///   - [variables] are the names of the unknown functions, which must be as
  ///     many as the equations;
  ///   - [startValues] contains the value of each variable at [start], or
  ///     `null` when it is unknown;
  ///   - [endValues] contains the value of each variable at [end], or `null`
  ///     when it is unknown;
  ///   - [start] and [end] are the values of the independent variable at the
  ///     two ends of the interval;
  ///   - [timeVariable] is the name of the independent variable.
  ///
  /// Throws an [OdeException] if:
  ///   - [equations] is empty, or
  ///   - the number of equations is different from the number of variables,
  ///     or
  ///   - an equation cannot be parsed (it is malformed or it contains a name
  ///     that is neither a variable, nor the time variable, nor a constant),
  ///     or
  ///   - the length of [startValues] or [endValues] is different from the
  ///     number of variables, or
  ///   - [startValues] or [endValues] contains NaN or infinite values, or
  ///   - the number of known values in [startValues] and [endValues] is
  ///     different from the number of variables, or
  ///   - [start] or [end] is NaN or infinite, or
  ///   - [start] is equal to [end].
  ///
  /// Throws an [ExpressionParserException] if the names of the variables or
  /// the name of the time variable are not valid, or if the time variable has
  /// the same name of a variable (see [MultiExpressionParser] for the rules).
  new({
    required List<String> equations,
    required List<String> variables,
    required List<double?> startValues,
    required List<double?> endValues,
    required this.start,
    required this.end,
    this.timeVariable = 't',
  }) : equations = List.unmodifiable(equations),
       variables = List.unmodifiable(variables),
       startValues = List.unmodifiable(startValues),
       endValues = List.unmodifiable(endValues) {
    checkOdeEquations(
      parser: MultiExpressionParser(variables: [timeVariable, ...variables]),
      equations: equations,
      variables: variables,
      timeVariable: timeVariable,
    );

    if (startValues.length != variables.length ||
        endValues.length != variables.length) {
      throw OdeException(
        'There must be ${variables.length} start values and end values (one '
        'for each variable) but there are ${startValues.length} start values '
        'and ${endValues.length} end values.',
      );
    }

    final knownValues = [...startValues, ...endValues].nonNulls;

    if (!knownValues.every((value) => value.isFinite)) {
      throw const OdeException(
        'The start values and the end values must be finite or null.',
      );
    }

    if (knownValues.length != variables.length) {
      throw OdeException(
        'There must be ${variables.length} boundary conditions (one for each '
        'variable) but there are ${knownValues.length}: the number of known '
        'start values and end values must be equal to the number of '
        'variables.',
      );
    }

    checkOdeInterval(start: start, end: end);
  }

  /// The right-hand sides of the equations: the i-th one is the derivative of
  /// the i-th variable. This list cannot be modified.
  final List<String> equations;

  /// The names of the unknown functions, in the same order of [equations],
  /// [startValues] and [endValues]. This list cannot be modified.
  final List<String> variables;

  /// The value of each variable at [start], or `null` when it is unknown. This
  /// list cannot be modified.
  final List<double?> startValues;

  /// The value of each variable at [end], or `null` when it is unknown. This
  /// list cannot be modified.
  final List<double?> endValues;

  /// The value of the independent variable at the first end of the interval.
  final double start;

  /// The value of the independent variable at the other end of the interval.
  /// It can be smaller than [start].
  final double end;

  /// The name of the independent variable, which can appear in [equations].
  final String timeVariable;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is BvpSolver) {
      return runtimeType == other.runtimeType &&
          NonLinearSystemUtils.sameItems(equations, other.equations) &&
          NonLinearSystemUtils.sameItems(variables, other.variables) &&
          NonLinearSystemUtils.sameItems(startValues, other.startValues) &&
          NonLinearSystemUtils.sameItems(endValues, other.endValues) &&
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
    Object.hashAll(startValues),
    Object.hashAll(endValues),
    start,
    end,
    timeVariable,
  );

  /// Returns the equations followed by the boundary conditions, for example
  /// `d(y, v)/dt = [v, -y], y(0.0) = 0.0, y(1.0) = 1.0`.
  @override
  String toString() {
    String conditions(List<double?> values, double time) =>
        Iterable<int>.generate(
              variables.length,
            )
            .where((i) => values[i] != null)
            .map((i) => ', ${variables[i]}($time) = ${values[i]}')
            .join();

    return 'd(${variables.join(', ')})/d$timeVariable = '
        '[${equations.join(', ')}]'
        '${conditions(startValues, start)}${conditions(endValues, end)}';
  }

  /// Solves the boundary value problem and returns the [OdeSolution] of the
  /// initial value problem whose initial values satisfy all the boundary
  /// conditions.
  OdeSolution solve();
}
