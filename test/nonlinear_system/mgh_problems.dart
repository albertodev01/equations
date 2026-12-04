/// A system of nonlinear equations used to test the solvers, with its
/// standard initial guess. The problems come from the collection of Moré,
/// Garbow and Hillstrom.
final class MghProblem {
  /// Creates a test problem.
  const new({
    required this.name,
    required this.functions,
    required this.variables,
    required this.initialGuess,
    this.solution,
  });

  /// The name of the problem (and its size, when it is variable).
  final String name;

  /// The functions `F` such that `F(x) = 0`.
  final List<String> functions;

  /// The names of the variables (`x1`, `x2`, ...).
  final List<String> variables;

  /// The standard initial guess.
  final List<double> initialGuess;

  /// The solution, when the system has only one solution. It's `null` when
  /// the system has more than one solution, so a solver can find any of them.
  final List<double>? solution;

  @override
  String toString() => name;
}

/// The names of `n` variables: `x1`, `x2`, ..., `xn`.
List<String> _variables(int n) => List.generate(n, (i) => 'x${i + 1}');

/// The sum of the given [terms], in parentheses.
String _sum(Iterable<String> terms) => '(${terms.join(' + ')})';

/// The coefficients of the Chebyshev polynomial of the first kind `T_degree`,
/// from the constant term to the leading term. They are computed with the
/// recurrence `T_(k+1)(y) = 2*y*T_k(y) - T_(k-1)(y)`.
List<int> _chebyshev(int degree) {
  var previous = [1];
  var current = [0, 1];

  if (degree == 0) {
    return previous;
  }

  for (var k = 1; k < degree; k++) {
    final next = List.generate(
      k + 2,
      (i) =>
          (i > 0 ? 2 * current[i - 1] : 0) -
          (i < previous.length ? previous[i] : 0),
    );
    previous = current;
    current = next;
  }

  return current;
}

/// Rosenbrock function (problem 1), `n = 2`.
const rosenbrock = MghProblem(
  name: 'Rosenbrock',
  functions: ['10*(x2 - x1^2)', '1 - x1'],
  variables: ['x1', 'x2'],
  initialGuess: [-1.2, 1],
  solution: [1, 1],
);

/// Freudenstein and Roth function (problem 2), `n = 2`. From the standard
/// initial guess, the solvers usually reach a local minimum of the norm close
/// to `(11.41, -0.8968)`, which is not a solution.
const freudensteinRoth = MghProblem(
  name: 'Freudenstein-Roth',
  functions: [
    '-13 + x1 + ((5 - x2)*x2 - 2)*x2',
    '-29 + x1 + ((x2 + 1)*x2 - 14)*x2',
  ],
  variables: ['x1', 'x2'],
  initialGuess: [0.5, -2],
  solution: [5, 4],
);

/// Powell badly scaled function (problem 3), `n = 2`.
const powellBadlyScaled = MghProblem(
  name: 'Powell badly scaled',
  functions: ['10000*x1*x2 - 1', 'e^(-x1) + e^(-x2) - 1.0001'],
  variables: ['x1', 'x2'],
  initialGuess: [0, 1],
  solution: [1.0981593296997149e-5, 9.106146739867290],
);

/// Helical valley function (problem 7), `n = 3`. The angle `theta` is
/// `atan(x2/x1)/(2*pi)` when `x1 > 0` and `atan(x2/x1)/(2*pi) + 0.5` when
/// `x1 < 0`, which is written as a single expression with `abs`.
const helicalValley = MghProblem(
  name: 'Helical valley',
  functions: [
    '10*(x3 - 10*(atan(x2/x1)/(2*pi) + 0.25*(1 - x1/abs(x1))))',
    '10*(sqrt(x1^2 + x2^2) - 1)',
    'x3',
  ],
  variables: ['x1', 'x2', 'x3'],
  initialGuess: [-1, 0, 0],
  solution: [1, 0, 0],
);

/// Powell singular function (problem 13), `n = 4`. The Jacobian matrix is
/// singular at the solution.
const powellSingular = MghProblem(
  name: 'Powell singular',
  functions: [
    'x1 + 10*x2',
    'sqrt(5)*(x3 - x4)',
    '(x2 - 2*x3)^2',
    'sqrt(10)*(x1 - x4)^2',
  ],
  variables: ['x1', 'x2', 'x3', 'x4'],
  initialGuess: [3, -1, 0, 1],
  solution: [0, 0, 0, 0],
);

/// Wood function (problem 14), `n = 4`, as the system of equations of
/// MINPACK-1 (half the gradient of the Wood function).
const wood = MghProblem(
  name: 'Wood',
  functions: [
    '-200*x1*(x2 - x1^2) - (1 - x1)',
    '200*(x2 - x1^2) + 20.2*(x2 - 1) + 19.8*(x4 - 1)',
    '-180*x3*(x4 - x3^2) - (1 - x3)',
    '180*(x4 - x3^2) + 20.2*(x4 - 1) + 19.8*(x2 - 1)',
  ],
  variables: ['x1', 'x2', 'x3', 'x4'],
  initialGuess: [-3, -1, -3, -1],
);

/// Chebyquad function (problem 35), with `m = n`. It has a solution when `n`
/// is 1, ..., 7 or 9, and any permutation of a solution is a solution too.
MghProblem chebyquad(int n) => MghProblem(
  name: 'Chebyquad (n = $n)',
  functions: List.generate(n, (index) {
    final degree = index + 1;
    final coefficients = _chebyshev(degree);

    // The average of T_degree(2*x_j - 1) over the variables
    final average = _sum(
      List.generate(n, (j) {
        final y = '(2*x${j + 1} - 1)';

        return _sum(
          List.generate(
            coefficients.length,
            (power) => '${coefficients[power]}*$y^$power',
          ).where((term) => !term.startsWith('0*')),
        );
      }),
    );

    // The integral of T_degree(2*x - 1) on [0, 1] is 0 when the degree is odd
    // and -1/(degree^2 - 1) when the degree is even
    return degree.isOdd
        ? '$average/$n'
        : '$average/$n + 1/${degree * degree - 1}';
  }),
  variables: _variables(n),
  initialGuess: List.generate(n, (j) => (j + 1) / (n + 1)),
);

/// Brown almost-linear function (problem 27). It has more than one solution:
/// `(1, ..., 1)` is one of them.
MghProblem brownAlmostLinear(int n) => MghProblem(
  name: 'Brown almost-linear (n = $n)',
  functions: [
    ...List.generate(
      n - 1,
      (k) => 'x${k + 1} + ${_sum(_variables(n))} - ${n + 1}',
    ),
    '${_variables(n).join('*')} - 1',
  ],
  variables: _variables(n),
  initialGuess: List.filled(n, 0.5),
);

/// Discrete boundary value function (problem 28).
MghProblem discreteBoundaryValue(int n) => MghProblem(
  name: 'Discrete boundary value (n = $n)',
  functions: List.generate(n, (index) {
    final i = index + 1;
    final previous = i > 1 ? ' - x${i - 1}' : '';
    final next = i < n ? ' - x${i + 1}' : '';

    // h^2/2 = 1/(2*(n + 1)^2) and t_i = i/(n + 1)
    return '2*x$i$previous$next + '
        '(x$i + $i/${n + 1} + 1)^3/${2 * (n + 1) * (n + 1)}';
  }),
  variables: _variables(n),
  initialGuess: List.generate(n, (index) {
    final t = (index + 1) / (n + 1);
    return t * (t - 1);
  }),
);

/// Discrete integral equation function (problem 29).
MghProblem discreteIntegralEquation(int n) => MghProblem(
  name: 'Discrete integral equation (n = $n)',
  functions: List.generate(n, (index) {
    final i = index + 1;
    String cube(int j) => '(x$j + $j/${n + 1} + 1)^3';

    // t_j = j/(n + 1), and the two sums are for j <= i and j > i
    final lower = _sum(
      List.generate(i, (j) => '${j + 1}/${n + 1}*${cube(j + 1)}'),
    );
    final upper = i < n
        ? _sum(
            List.generate(
              n - i,
              (j) => '${n - i - j}/${n + 1}*${cube(i + j + 1)}',
            ),
          )
        : '0';

    return 'x$i + ((${n + 1 - i}/${n + 1})*$lower + '
        '($i/${n + 1})*$upper)/${2 * (n + 1)}';
  }),
  variables: _variables(n),
  initialGuess: List.generate(n, (index) {
    final t = (index + 1) / (n + 1);
    return t * (t - 1);
  }),
);

/// Trigonometric function (problem 26).
MghProblem trigonometric(int n) => MghProblem(
  name: 'Trigonometric (n = $n)',
  functions: List.generate(n, (index) {
    final i = index + 1;
    final cosines = _sum(List.generate(n, (j) => 'cos(x${j + 1})'));

    return '$n - $cosines + $i*(1 - cos(x$i)) - sin(x$i)';
  }),
  variables: _variables(n),
  initialGuess: List.filled(n, 1 / n),
);

/// Variably dimensioned function (problem 25), as the system of equations of
/// MINPACK-1. The only solution is `(1, ..., 1)`.
MghProblem variablyDimensioned(int n) {
  final sum = _sum(List.generate(n, (j) => '${j + 1}*(x${j + 1} - 1)'));

  return MghProblem(
    name: 'Variably dimensioned (n = $n)',
    functions: List.generate(
      n,
      (index) => 'x${index + 1} - 1 + ${index + 1}*$sum*(1 + 2*$sum^2)',
    ),
    variables: _variables(n),
    initialGuess: List.generate(n, (j) => 1 - (j + 1) / n),
    solution: List.filled(n, 1),
  );
}

/// Broyden tridiagonal function (problem 30).
MghProblem broydenTridiagonal(int n) => MghProblem(
  name: 'Broyden tridiagonal (n = $n)',
  functions: List.generate(n, (index) {
    final i = index + 1;
    final previous = i > 1 ? ' - x${i - 1}' : '';
    final next = i < n ? ' - 2*x${i + 1}' : '';

    return '(3 - 2*x$i)*x$i$previous$next + 1';
  }),
  variables: _variables(n),
  initialGuess: List.filled(n, -1),
);

/// Broyden banded function (problem 31).
MghProblem broydenBanded(int n) => MghProblem(
  name: 'Broyden banded (n = $n)',
  functions: List.generate(n, (index) {
    final i = index + 1;
    final band = List.generate(n, (j) => j + 1)
        .where((j) => j != i && j >= i - 5 && j <= i + 1)
        .map((j) => 'x$j*(1 + x$j)');

    return 'x$i*(2 + 5*x$i^2) + 1 - ${_sum(band)}';
  }),
  variables: _variables(n),
  initialGuess: List.filled(n, -1),
);

/// All the test problems.
final List<MghProblem> mghProblems = [
  rosenbrock,
  freudensteinRoth,
  powellBadlyScaled,
  helicalValley,
  powellSingular,
  wood,
  chebyquad(5),
  brownAlmostLinear(10),
  discreteBoundaryValue(10),
  discreteIntegralEquation(10),
  trigonometric(10),
  variablyDimensioned(10),
  broydenTridiagonal(10),
  broydenBanded(10),
];
