# Examples

Here is a quick overview of the main features of the `equations` package. For more details and examples, see the articles on the repository's Wiki:

 - [Algebraic equations](https://github.com/albertodev01/equations/wiki/Algebraic-equations), for solving polynomial equations
 - [Nonlinear equations](https://github.com/albertodev01/equations/wiki/Nonlinear-equations), for solving nonlinear equations
 - [Systems of equations](https://github.com/albertodev01/equations/wiki/Systems-of-equations), for solving systems of linear equations
 - [Systems of nonlinear equations](https://github.com/albertodev01/equations/wiki/Systems-of-nonlinear-equations), for solving systems of nonlinear equations
 - [Ordinary differential equations](https://github.com/albertodev01/equations/wiki/Ordinary-differential-equations), for solving initial value problems with fixed-step and adaptive Runge-Kutta methods
 - [Utilities](https://github.com/albertodev01/equations/wiki/Utilities), for working with matrices, evaluating integrals, interpolating data, and more

Everything is exported by a single library:

```dart
import 'package:equations/equations.dart';
```

## Algebraic (polynomial) equations

Polynomials are represented by subtypes of the sealed `Algebraic` class:

| Degree | Type | Root-finding method |
|--------|------|---------------------|
| 0 | `Constant` | none |
| 1 | `Linear` | closed form |
| 2 | `Quadratic` | closed form |
| 3 | `Cubic` | closed form |
| 4 | `Quartic` | closed form |
| any | `GenericAlgebraic` | iterative (Durand-Kerner) |

Coefficients are `Complex` numbers, listed from the highest degree to the lowest. Every type also has a `realEquation` constructor that takes `double` values.

```dart
// f(x) = ix^3 + (-2 + 5i)x + 7
final equation = Cubic(
  a: const Complex.i(),
  c: const Complex(-2, 5),
  d: const Complex.fromReal(7),
);
final solutions = equation.solutions();

// -1.0447245173314326 + 1.779297792074603i
// 0.3113353509227148 - 2.7574534545940717i
// 0.7333891664087181 + 0.9781556625194694i
solutions.forEach(print);
```

Besides finding roots, a polynomial can be evaluated, differentiated, factored, and used to solve inequalities:

```dart
// f(x) = x^2 - 3x + 2
final quadratic = Quadratic.realEquation(a: 1, b: -3, c: 2);

print(quadratic.discriminant()); // 1
print(quadratic.solutions()); // [2, 1]
print(quadratic.realEvaluateOn(5)); // 12
print(quadratic.derivative()); // f(x) = 2x + -3
print(quadratic.factor()); // [f(x) = 1x + -2, f(x) = 1x + -1]

// x^2 - 3x + 2 < 0
// [Interval(start: 1.0, end: 2.0, isInclusive: false)]
print(
  quadratic.solveInequality(inequalityType: AlgebraicInequalityType.lessThan),
);
```

When you don't know the degree in advance, use `Algebraic.from` or `Algebraic.fromReal`. They return the most specific type for the given coefficients. Polynomials also support the `+`, `-`, `*` and `/` operators:

```dart
print(Algebraic.fromReal([1, 0, -4]).runtimeType); // Quadratic
print(Algebraic.fromReal([1, 0, -1, 0, 0, 3]).runtimeType); // GenericAlgebraic

// (x^2 - 4) / (x - 2)
// (quotient: f(x) = 1x + 2, remainder: f(x) = 0)
print(Algebraic.fromReal([1, 0, -4]) / Algebraic.fromReal([1, -2]));
```

## Nonlinear equations

Nonlinear equations are subtypes of `NonLinear`. The function is a `String` in the `x` variable, so it can come straight from user input. The available root-finding algorithms are:

 - `Bisection`, `Brent`, `Chords`, `RegulaFalsi` and `Ridders`, which need an interval `[a, b]` where `f(a)` and `f(b)` have opposite signs;
 - `Secant`, which needs two starting points `a` and `b`;
 - `Newton` and `Steffensen`, which need a single starting point `x0`.

Each solver also accepts a `tolerance` and a `maxSteps` parameter. The `solve()` method returns a record with every guess the algorithm made, plus estimates of its convergence rate and efficiency:

```dart
// f(x) = x^e - cos(x)
final newtonRaphson = Newton(function: 'x^e-cos(x)', x0: 0.5);
final (:guesses, :convergence, :efficiency) = newtonRaphson.solve();

print(guesses.last); // 0.8560552934767535
print(guesses.length); // 6
print(convergence); // 1.9998869100930123 (Newton converges quadratically)
print(efficiency); // 1.1224514697994163
```

If you don't have a good starting point, a bracketing method is the safer choice:

```dart
// f(x) = x^3 - x - 2, which changes sign on [1, 2]
final brent = Brent(function: 'x^3-x-2', a: 1, b: 2);

print(brent.solve().guesses.last); // 1.5213797068045676
```

Functions are parsed by `ExpressionParser`, which supports `+`, `-`, `*`, `/`, `^`, functions such as `sqrt`, `abs`, `sin`, `cos`, `log` and constants such as `pi` and `e`. You can also use the parser directly:

```dart
print(const ExpressionParser().evaluateOn('sqrt(x)+2*x', 4)); // 10.0
```

> **Note:** Multiplication always needs the `*` symbol (write `2*x`, not `2x`), and negation binds more tightly than the power, so `-x^2` means `(-x)^2`. Write `-(x^2)` instead.

## Systems of equations

Systems of linear equations have the form `Ax = b`, where `A` is a square `RealMatrix` and `b` is the list of known values. The solvers are subtypes of `SystemSolver`:

 - **direct methods**: `GaussianElimination`, `LUSolver` and `CholeskySolver` (for symmetric positive-definite matrices);
 - **iterative methods**: `JacobiSolver`, `GaussSeidelSolver` and `SORSolver`, which accept an initial guess `x0` and work best with diagonally dominant matrices.

```dart
// [1.0, 0.0, 1.0 | 6.0]
// [0.0, 2.0, 0.0 | 5.0]
// [1.0, 0.0, 3.0 | -2.0]
final solver = LUSolver(
  matrix: RealMatrix.fromData(
    rows: 3,
    columns: 3,
    data: const [
      [1, 0, 1],
      [0, 2, 0],
      [1, 0, 3],
    ],
  ),
  knownValues: [6, 5, -2],
);
final solutions = solver.solve();

// 10.0
// 2.5
// -4.0
solutions.forEach(print);

// LUSolver can reuse its factorization with other known values
print(solver.solveFor([1, 2, 3])); // [0.0, 1.0, 1.0]
```

Iterative solvers return an approximation, so it's a good idea to check the residual norm `||Ax - b||`:

```dart
final sor = SORSolver(
  matrix: RealMatrix.fromData(
    rows: 3,
    columns: 3,
    data: const [
      [4, 1, 0],
      [1, 4, 1],
      [0, 1, 4],
    ],
  ),
  knownValues: [5, 6, 5],
  w: 1.25,
);
final result = sor.solve();

print(sor.isDiagonallyDominant()); // true
print(result); // [1.0000000000085585, 0.9999999999961493, 1.0000000000047482]
print(sor.computeResidualNorm(result)); // 3.4011845726858726e-11
```

## Systems of nonlinear equations

Systems of `n` nonlinear equations in `n` unknowns are subtypes of `NonLinearSystem`. Write each equation as a function that must be zero, so that the system is `F(x) = 0`, and give the names of the variables and an initial guess (one value per variable, in the same order). The available solvers are:

 - `NewtonSystem`, which evaluates the Jacobian matrix on each step and converges quadratically close to a solution;
 - `Broyden`, a quasi-Newton method that updates an approximation of the Jacobian matrix instead of evaluating it. Its steps are cheaper, but it needs more of them;
 - `LevenbergMarquardt`, which minimizes `||F(x)||^2` with a damping factor that moves each step between the Newton direction and the steepest descent direction. It is the most robust of the three: it also works where the Jacobian matrix is singular, and when it fails it's because it reached a local minimum of `||F(x)||` that is not a solution.

`NewtonSystem` and `Broyden` use a line search, so they also converge from many initial guesses where the plain Newton's method diverges. The Jacobian matrix is approximated numerically, so you don't have to compute any derivative.

```dart
// x^2 + y^2 + z^2 = 14
// x*y - z = -1
// x + y^2 = 5
final newton = NewtonSystem(
  functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
  variables: ['x', 'y', 'z'],
  initialGuess: [1.5, 1.5, 2.5],
);
final (:solution, :guesses, :residual, :converged) = newton.solve();

print(solution); // [1.0, 2.0, 3.0]
print(guesses.length); // 5
print(residual); // 0.0, the norm of F at the solution
print(converged); // true

final broyden = Broyden(
  functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
  variables: ['x', 'y', 'z'],
  initialGuess: [1.5, 1.5, 2.5],
);

print(broyden.solve().solution); // [0.9999999999999999, 2.0, 3.0]
```

Use `LevenbergMarquardt` when `NewtonSystem` fails because the Jacobian matrix is singular. For example, the Jacobian matrix of this system is singular at the initial guess, so Newton's method can't compute the first step:

```dart
// x^2 = y
// x + y = 2
final levenbergMarquardt = LevenbergMarquardt(
  functions: ['x^2 - y', 'x + y - 2'],
  variables: ['x', 'y'],
  initialGuess: [-0.5, 0],
);

print(levenbergMarquardt.solve().solution); // [0.9999999999999689, 0.9999999999998973]
```

A nonlinear system can have more than one solution, and the solvers return the one they reach from the initial guess. The system above has four real solutions, so a different initial guess can give a different one:

```dart
final other = NewtonSystem(
  functions: ['x^2 + y^2 + z^2 - 14', 'x*y - z + 1', 'x + y^2 - 5'],
  variables: ['x', 'y', 'z'],
  initialGuess: [-1, -2, 3],
);

print(other.solve().solution); // [-0.7414035117641229, -2.396122599485286, 2.7764937098757696]
```

When the maximum number of steps (`maxSteps`) is reached, `solve()` returns the last point with `converged` set to `false`, so always check it:

```dart
// x^2 + 1 = 0 has no real solutions
final result = NewtonSystem(
  functions: ['x^2 + 1'],
  variables: ['x'],
  initialGuess: [0.5],
).solve();

print(result.converged); // false
print(result.residual); // 1.0
```

You can also evaluate the functions and their Jacobian matrix at any point:

```dart
print(newton.evaluateOn([1, 2, 3])); // [0.0, 0.0, 0.0]
// A RealMatrix with (approximately) these rows:
// [2, 4, 6]
// [2, 1, -1]
// [1, 4, 0]
print(newton.evaluateJacobianOn([1, 2, 3]));
```

The functions are parsed by `MultiExpressionParser`, which has the same syntax as `ExpressionParser` but supports any number of variables. A variable name starts with a letter, followed by letters, digits or underscores (such as `x`, `y2` or `alpha`), and it can't be the name of a constant or a function, such as `e` or `sin`. You can also use the parser directly:

```dart
final parser = MultiExpressionParser(variables: ['x', 'y']);
print(parser.evaluateOn('x^2 + 3*y', [2, 1])); // 7.0
```

## Ordinary differential equations

Initial value problems `y' = f(t, y)`, with `y(start) = y0`, are solved by `OdeSolver` types. Give the right-hand side of each equation (the i-th one is the derivative of the i-th variable), the names of the variables, their initial values, and the interval from `start` to `end`. The independent variable is called `t` by default, and you can change it with `timeVariable`:

```dart
// y' = 2x, with y(0) = 0
final solution = RungeKutta4(
  equations: ['2*x'],
  variables: ['y'],
  initialValues: [0],
  start: 0,
  end: 1,
  steps: 10,
  timeVariable: 'x',
).solve();

print(solution.times.length); // 11, from 0 to 1 with steps of 0.1
print(solution.values.last); // [1.0], since y = x^2
print(solution.evaluations); // 41
```

A system has one expression and one initial value per variable, in the same order. For example, the Lotka-Volterra (predator-prey) equations `x' = x - x*y` and `y' = x*y - y`:

```dart
final lotkaVolterra = DormandPrince(
  equations: ['x - x*y', 'x*y - y'],
  variables: ['x', 'y'],
  initialValues: [2, 1],
  start: 0,
  end: 10,
);
final OdeSolution(:times, :values, :derivatives) = lotkaVolterra.solve();

print(times.length); // 42
print(values.last); // [0.4503092825753599, 0.6952727063522675]
print(derivatives.first); // [0.0, 1.0], the equations at t = 0
```

An equation with higher-order derivatives can be rewritten as a system of first-order equations. For example, `x'' = -x` becomes `x' = v` and `v' = -x`, where `v` is the velocity:

```dart
import 'dart:math' as math;

final oscillator = RungeKutta4(
  equations: ['v', '-x'],
  variables: ['x', 'v'],
  initialValues: [1, 0],
  start: 0,
  end: math.pi,
  steps: 100,
).solve();

print(oscillator.values.last); // [-0.9999999993324507, -2.5492652336311927e-8], about [cos(pi), -sin(pi)]
```

The solvers are of two kinds:

 - `FixedStepOdeSolver` types divide the interval into `steps` steps of the same size (100 by default). They are `ExplicitEuler` (order 1), `Heun` and `MidpointMethod` (order 2) and `RungeKutta4` (order 4). Doubling the number of steps divides the error by about `2^order`;
 - `AdaptiveOdeSolver` types choose the size of each step so that its error satisfies a relative and an absolute tolerance (`1e-6` and `1e-9` by default). They are `BogackiShampine` (order 3), `RungeKuttaFehlberg` (order 4) and `DormandPrince` (order 5). Use `DormandPrince` when you don't know which step size to choose.

For example, on `y' = -2*t*y` with `y(0) = 1` from `t = 0` to `t = 2`, whose solution is `exp(-t^2)`:

| Solver | Steps | Evaluations | Error at `t = 2` |
|---|---|---|---|
| `ExplicitEuler` | 100 | 101 | 1.2e-3 |
| `RungeKutta4` | 100 | 401 | 8.8e-9 |
| `DormandPrince` | 22 | 158 | 2.3e-8 |
| `DormandPrince` with tolerances `1e-10` and `1e-12` | 108 | 674 | 2.1e-12 |

```dart
final accurate = DormandPrince(
  equations: ['-2*t*y'],
  variables: ['y'],
  initialValues: [1],
  start: 0,
  end: 2,
  relativeTolerance: 1e-10,
  absoluteTolerance: 1e-12,
).solve();

print(accurate.values.last); // [0.018315638890851704], exp(-4) = 0.01831563888873418
```

The steps of an adaptive solver are not equally spaced, so use `evaluateAt` to get the solution at any time between `start` and `end`. It interpolates between the two closest steps:

```dart
final lotkaVolterraSolution = lotkaVolterra.solve();

print(lotkaVolterraSolution.times.take(3)); // (0.0, 0.04642168778562767, 0.2496780985091268)
print(lotkaVolterraSolution.evaluateAt(5)); // [1.0051298173768266, 0.40638415007995493]
```

When `end` is smaller than `start`, the equations are integrated backwards in time. The solvers are explicit methods, so they're meant for non-stiff equations: on stiff equations (such as `y' = -1000*(y - cos(t))`), they need very small steps.

## Utilities

### Matrices

`RealMatrix` and `ComplexMatrix` share the same API, which supports the usual operators (`+`, `-`, `*`, `/`), as well as determinants, inverses, eigenvalues and the LU, Cholesky, QR, SVD and eigen decompositions.

```dart
final matrix = RealMatrix.fromData(
  rows: 2,
  columns: 2,
  data: const [
    [2, 1],
    [1, 3],
  ],
);

print(matrix(0, 1)); // 1.0
print(matrix.determinant()); // 5.0
print(matrix.isSymmetric()); // true
print(matrix.characteristicPolynomial()); // f(x) = 1x^2 + -5x + 5
print(matrix.eigenvalues()); // [3.618033988749895, 1.381966011250105]

// [0.6000000000000001, -0.2]
// [-0.2, 0.4]
print(matrix.inverse());

// The decompositions return a list of matrices: [Q, R] in this case
final [q, r] = matrix.qrDecomposition();
```

### Complex numbers

`Complex` is an immutable type with arithmetic operators and common functions, such as `abs`, `conjugate`, `sqrt`, `pow`, `exp`, `log` and trigonometric functions.

```dart
const z = Complex(3, 4);
const w = Complex(1, -2);

print(z + w); // 4 + 2i
print(z * w); // 11 - 2i
print(z / w); // -1 + 2i
print(z.abs()); // 5.0
print(z.conjugate()); // 3 - 4i
print(z.sqrt()); // 2 + 1i
print(z.toStringAsFixed(2)); // 3.00 + 4.00i

// Fractions, from the 'fraction' package (re-exported by 'equations')
final fromFractions = Complex.fromFraction(Fraction(1, 2), Fraction(3, 4));
print(fromFractions.toStringAsFraction()); // 1/2 + 3/4i

// Polar form: r = 5.0, phi = 0.927... rad
print(z.toPolarCoordinates());
```

> **Note:** `nthRoot` returns the principal root, which is not always the real one. For example, `Complex.fromReal(-8).nthRoot(3)` returns `1 + 1.732...i`, not `-2`.

### Numerical integration

Integrals are computed by subtypes of `NumericalIntegration`. `MidpointRule`, `TrapezoidalRule`, `SimpsonRule`, `BooleRule` and `GaussLegendreRule` split the interval into a fixed number of `intervals`. `AdaptiveQuadrature` refines the parts of the interval where the function changes quickly, and is usually the most accurate choice.

```dart
// The exact value is -7.71303286111434...
const simpson = SimpsonRule(
  function: 'sin(x)*e^x',
  lowerBound: 2,
  upperBound: 4,
);
const adaptive = AdaptiveQuadrature(
  function: 'sin(x)*e^x',
  lowerBound: 2,
  upperBound: 4,
);

print(simpson.integrate().result); // -7.713030258466236
print(adaptive.integrate().result); // -7.713032861114337
```

### Interpolation

Interpolation types build a curve through a list of `InterpolationNode`s and evaluate it with `compute`. The available types are `LinearInterpolation` (exactly 2 nodes), `PolynomialInterpolation`, `NewtonInterpolation` and `SplineInterpolation`.

```dart
const nodes = [
  InterpolationNode(x: 0, y: 1),
  InterpolationNode(x: 1, y: 3),
  InterpolationNode(x: 2, y: 2),
  InterpolationNode(x: 3, y: 5),
];
const polynomial = PolynomialInterpolation(nodes: nodes);

print(polynomial.compute(1.5)); // 2.4375000000000004
print(const SplineInterpolation(nodes: nodes).compute(1.5)); // 2.5

// f(x) = 1.1666666666666667x^3 + -5x^2 + 5.833333333333334x + 1
print(polynomial.buildPolynomial());
```

## Error handling

When the input is invalid (for example, a singular matrix, a malformed expression or an interval that doesn't bracket a root), the package throws a subtype of `EquationException`, such as `AlgebraicException`, `NonlinearException`, `NonlinearSystemException`, `OdeException`, `MatrixException` or `SystemSolverException`.

```dart
try {
  Bisection(function: 'x^2+1', a: -1, b: 1).solve();
} on NonlinearException catch (e) {
  // The root is not bracketed in [-1.0, 1.0]. f(a) and f(b) must have opposite signs.
  print(e.message);
}
```
