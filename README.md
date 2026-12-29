<p align="center">
<img src="https://raw.githubusercontent.com/albertodev01/equations/master/assets/equations_logo.svg" height="64" alt="equations logo" />
</p>
<p align="center">An equation-solving library written purely in Dart.</p>
<p align="center">
  <a href="https://github.com/albertodev01/equations/actions"><img src="https://github.com/albertodev01/equations/actions/workflows/equations_ci.yml/badge.svg" alt="CI status" /></a>
  <a href="https://github.com/albertodev01/equations/stargazers"><img src="https://img.shields.io/github/stars/albertodev01/equations.svg?style=flat&logo=github&colorB=blue&label=stars" alt="Stars count on GitHub" /></a>
  <a href="https://pub.dev/packages/equations"><img src="https://img.shields.io/pub/v/equations.svg?style=flat&logo=dart&colorB=blue" alt="Latest version on pub.dev" /></a>
</p>

---

`equations` is a package for solving equations. Whether you're building a CLI application, a web server, or a cross-platform Flutter app, `equations` has you covered. With this package, you can:

- solve polynomial equations and inequalities with `Algebraic` types;
- solve nonlinear equations with `NonLinear` types;
- solve systems of nonlinear equations with `NonLinearSystem` types;
- solve ordinary differential equations (initial value problems) with `OdeSolver` types;
- solve boundary value problems for ordinary differential equations with `BvpSolver` types;
- solve systems of linear equations with `SystemSolver` types (or `ComplexSystemSolver` types, when some values are complex).

The package also provides utilities for:

- working with real and complex matrices, with `RealMatrix` and `ComplexMatrix`;
- working with complex numbers, with `Complex`;
- evaluating integrals, with `NumericalIntegration` types;
- interpolating data, with `Interpolation` types.

For example, `Complex` values can be created from numbers or parsed from strings in the `a + bi` form:

```dart
const a = Complex(2, 3);
final b = Complex.fromString('1/2 - 4i');

print(a + b); // 2.5 - 1i
print(Complex.tryParse('2 +')); // null
```

The latest API documentation, generated with `dart doc`, is hosted on [GitHub Pages](https://albertodev01.github.io/equations/). For more details on solving equations, and for examples of how to use this package, see the following Wiki articles:

- [Algebraic equations](https://github.com/albertodev01/equations/wiki/Algebraic-equations), for solving polynomial equations;
- [Nonlinear equations](https://github.com/albertodev01/equations/wiki/Nonlinear-equations), for solving nonlinear equations;
- [Systems of equations](https://github.com/albertodev01/equations/wiki/Systems-of-equations), for solving systems of equations;
- [Systems of nonlinear equations](https://github.com/albertodev01/equations/wiki/Systems-of-nonlinear-equations), for solving systems of nonlinear equations;
- [Ordinary differential equations](https://github.com/albertodev01/equations/wiki/Ordinary-differential-equations), for solving initial value problems with explicit and implicit (stiff) methods, and boundary value problems;
- [Utilities](https://github.com/albertodev01/equations/wiki/Utilities), for working with matrices, evaluating integrals, interpolating data, and more.
