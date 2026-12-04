import 'dart:math' as math;

/// A test problem for the bracketing methods: the function changes sign on
/// the `[a, b]` interval.
///
/// The problems come from G. E. Alefeld, F. A. Potra, Y. Shi, "Algorithm 748:
/// Enclosing Zeros of Continuous Functions", ACM Transactions on Mathematical
/// Software 21 (1995), pp. 327-344, which is the standard collection used to
/// test this kind of methods.
final class BracketingProblem {
  /// Creates a test problem.
  const new({
    required this.name,
    required this.function,
    required this.a,
    required this.b,
  });

  /// The name of the problem (with its parameters, when it has any).
  final String name;

  /// The function `f(x)`.
  final String function;

  /// The left endpoint of the interval.
  final double a;

  /// The right endpoint of the interval.
  final double b;

  @override
  String toString() => name;
}

/// A test problem for the open methods (Newton's, the secant and Steffensen's
/// methods), which start from a single initial guess.
final class OpenProblem {
  /// Creates a test problem.
  const new({
    required this.name,
    required this.function,
    required this.x0,
    required this.root,
  });

  /// The name of the problem.
  final String name;

  /// The function `f(x)`.
  final String function;

  /// The initial guess.
  final double x0;

  /// The root reached from [x0].
  final double root;

  /// The second initial guess of the secant method, computed as SciPy does
  /// when it's not given: `x0 * (1 + 1e-4) + 1e-4` (or `- 1e-4` when `x0` is
  /// negative).
  double get x1 => x0 * (1 + 1.0e-4) + (x0 >= 0 ? 1.0e-4 : -1.0e-4);

  @override
  String toString() => name;
}

/// The test problems of Alefeld, Potra and Shi, with all the parameters given
/// in the paper.
final List<BracketingProblem> bracketingProblems = [
  // Problem 1
  const BracketingProblem(
    name: 'APS 1',
    function: 'sin(x) - x/2',
    a: math.pi / 2,
    b: math.pi,
  ),

  // Problem 2: a sum of 20 terms with poles at i^2
  ...List.generate(10, (index) {
    final n = index + 1;
    final terms = List.generate(20, (i) {
      final k = i + 1;
      return '${(2 * k - 5) * (2 * k - 5)}/(x - ${k * k})^3';
    });

    return BracketingProblem(
      name: 'APS 2 (n = $n)',
      function: '-2*(${terms.join(' + ')})',
      a: n * n + 1.0e-9,
      b: (n + 1) * (n + 1) - 1.0e-9,
    );
  }),

  // Problem 3
  ...[(-40, -1), (-100, -2), (-200, -3)].map(
    (p) => BracketingProblem(
      name: 'APS 3 (a = ${p.$1}, b = ${p.$2})',
      function: '${p.$1}*x*e^(${p.$2}*x)',
      a: -9,
      b: 31,
    ),
  ),

  // Problem 4
  ...[4, 6, 8, 10, 12].map(
    (n) => BracketingProblem(
      name: 'APS 4 (a = 0.2, n = $n)',
      function: 'x^$n - 0.2',
      a: 0,
      b: 5,
    ),
  ),
  ...[4, 6, 8, 10, 12].map(
    (n) => BracketingProblem(
      name: 'APS 4 (a = 1, n = $n)',
      function: 'x^$n - 1',
      a: 0,
      b: 5,
    ),
  ),
  ...[8, 10, 12, 14].map(
    (n) => BracketingProblem(
      name: 'APS 4 (a = 1, n = $n, shifted)',
      function: 'x^$n - 1',
      a: -0.95,
      b: 4.05,
    ),
  ),

  // Problem 5
  const BracketingProblem(
    name: 'APS 5',
    function: 'sin(x) - 0.5',
    a: 0,
    b: 1.5,
  ),

  // Problem 6
  ...[1, 2, 3, 4, 5, 20, 40, 60, 80, 100].map(
    (n) => BracketingProblem(
      name: 'APS 6 (n = $n)',
      function: '2*x*e^(-$n) - 2*e^(-$n*x) + 1',
      a: 0,
      b: 1,
    ),
  ),

  // Problem 7
  ...[5, 10, 20].map(
    (n) => BracketingProblem(
      name: 'APS 7 (n = $n)',
      function: '${1 + (1 - n) * (1 - n)}*x - (1 - $n*x)^2',
      a: 0,
      b: 1,
    ),
  ),

  // Problem 8
  ...[2, 5, 10, 15, 20].map(
    (n) => BracketingProblem(
      name: 'APS 8 (n = $n)',
      function: 'x^2 - (1 - x)^$n',
      a: 0,
      b: 1,
    ),
  ),

  // Problem 9
  ...[1, 2, 4, 5, 8, 15, 20].map(
    (n) => BracketingProblem(
      name: 'APS 9 (n = $n)',
      function: '${1 + math.pow(1 - n, 4)}*x - (1 - $n*x)^4',
      a: 0,
      b: 1,
    ),
  ),

  // Problem 10
  ...[1, 5, 10, 15, 20].map(
    (n) => BracketingProblem(
      name: 'APS 10 (n = $n)',
      function: 'e^(-$n*x)*(x - 1) + x^$n',
      a: 0,
      b: 1,
    ),
  ),

  // Problem 11
  ...[2, 5, 15, 20].map(
    (n) => BracketingProblem(
      name: 'APS 11 (n = $n)',
      function: '($n*x - 1)/(${n - 1}*x)',
      a: 0.01,
      b: 1,
    ),
  ),

  // Problem 12
  ...List.generate(32, (index) {
    final n = index + 2;

    return BracketingProblem(
      name: 'APS 12 (n = $n)',
      function: 'x^(1/$n) - $n^(1/$n)',
      a: 1,
      b: 100,
    );
  }),

  // Problem 13: x*e^(-1/x^2) is 0 at x = 0, where the expression evaluates to
  // 0 too (because e^(-infinity) is 0)
  const BracketingProblem(
    name: 'APS 13',
    function: 'x*e^(-1/x^2)',
    a: -1,
    b: 4,
  ),
];

/// The test problems for the open methods.
const openProblems = <OpenProblem>[
  OpenProblem(
    name: 'x^3 + 4x^2 - 10',
    function: 'x^3 + 4*x^2 - 10',
    x0: 1,
    root: 1.3652300134140969,
  ),
  OpenProblem(
    name: 'sin(x)^2 - x^2 + 1',
    function: 'sin(x)^2 - x^2 + 1',
    x0: 1,
    root: 1.4044916482153412,
  ),
  OpenProblem(
    name: 'x^2 - e^x - 3x + 2',
    function: 'x^2 - e^x - 3*x + 2',
    x0: 2,
    root: 0.25753028543986076,
  ),
  OpenProblem(
    name: 'cos(x) - x',
    function: 'cos(x) - x',
    x0: 1.7,
    root: 0.7390851332151607,
  ),
  OpenProblem(
    name: '(x - 1)^3 - 1',
    function: '(x - 1)^3 - 1',
    x0: 3.5,
    root: 2,
  ),
  OpenProblem(
    name: 'x^3 - 10',
    function: 'x^3 - 10',
    x0: 1.5,
    root: 2.154434690031884,
  ),
  OpenProblem(
    name: 'x*e^(x^2) - sin(x)^2 + 3cos(x) + 5',
    function: 'x*e^(x^2) - sin(x)^2 + 3*cos(x) + 5',
    x0: -1,
    root: -1.2076478271309189,
  ),
  OpenProblem(
    name: 'e^(x^2 + 7x - 30) - 1',
    function: 'e^(x^2 + 7*x - 30) - 1',
    x0: 3.5,
    root: 3,
  ),
];
