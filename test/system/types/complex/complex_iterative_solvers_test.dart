import 'dart:math';

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import '../real/solver_checks.dart';
import 'complex_solver_checks.dart';

typedef _Steps = ({List<List<Complex>> steps, bool converged});

/// Builds an iterative solver and returns it with its `solveWithSteps` method.
typedef _Factory = (ComplexSystemSolver, _Steps Function()) Function(
  ComplexMatrix matrix,
  List<Complex> knownValues, {
  List<Complex>? x0,
  int maxSteps,
});

final _solvers = <String, _Factory>{
  'ComplexJacobiSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = ComplexJacobiSolver(
      matrix: matrix,
      knownValues: knownValues,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
  'ComplexGaussSeidelSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = ComplexGaussSeidelSolver(
      matrix: matrix,
      knownValues: knownValues,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
  'ComplexSORSolver': (matrix, knownValues, {x0, maxSteps = 1000}) {
    final solver = ComplexSORSolver(
      matrix: matrix,
      knownValues: knownValues,
      w: 0.9,
      x0: x0,
      maxSteps: maxSteps,
    );
    return (solver, solver.solveWithSteps);
  },
};

void main() {
  final dominant = complexMatrixOf([
    [c(5, 1), c(1, 1), c(0, -1)],
    [c(1), c(0, 6), c(2)],
    [c(1, -1), c(0, 2), c(-7)],
  ]);
  final solution = [c(1, 2), c(3, -1), c(0, -2)];
  final knownValues = multiplyComplex(dominant, solution);

  // Jacobi, Gauss-Seidel and SOR all diverge
  final divergent = complexMatrixOf([
    [c(1), c(0, 5)],
    [c(4), c(0, 1)],
  ]);

  for (final MapEntry(key: name, value: build) in _solvers.entries) {
    group(name, () {
      test('Converges for strictly diagonally dominant matrices', () {
        expectComplexVectorClose(
          build(dominant, knownValues).$1.solve(),
          solution,
        );

        final random = Random(11);
        for (var n = 1; n <= 10; ++n) {
          final matrix = withDominantDiagonal(
            randomComplexMatrix(n, random),
            random,
            phase: () => 2 * pi * random.nextDouble(),
          );
          final x = randomComplexVector(n, random);
          final solver = build(matrix, multiplyComplex(matrix, x)).$1;

          expect(ComplexSystemSolver.isDiagonallyDominant(matrix), isTrue);
          expectComplexVectorClose(solver.solve(), x, tolerance: 1e-7);
        }
      });

      test('Throws when the method diverges', () {
        expect(
          build(divergent, [c(1), c(1)]).$1.solve,
          throwsSolverException('diverged'),
        );
      });

      test("Throws when it doesn't converge within maxSteps", () {
        expect(
          build(dominant, knownValues, maxSteps: 3).$1.solve,
          throwsSolverException('did not converge within 3 steps'),
        );
      });

      test('Rejects invalid initial guesses and maxSteps', () {
        expect(
          () => build(dominant, knownValues, x0: [c(1)]),
          throwsSolverException('x0'),
        );
        expect(
          () => build(
            dominant,
            knownValues,
            x0: [c(1), c(0, double.infinity), c(1)],
          ),
          throwsSolverException('x0'),
        );
        expect(
          () => build(dominant, knownValues, maxSteps: 0),
          throwsSolverException('maxSteps'),
        );
      });

      test('Rejects zeros on the main diagonal only', () {
        expect(
          () => build(
            complexMatrixOf([
              [c(1), c(0, 1)],
              [c(1), c(0)],
            ]),
            [c(1), c(1)],
          ),
          throwsSolverException('diagonal'),
        );

        // The real part is zero, but the number isn't
        expect(build(divergent, [c(1), c(1)]).$1.size, equals(2));
      });

      test('Equality depends on x0 and maxSteps', () {
        final solver = build(dominant, knownValues).$1;
        final zeros = List<Complex>.filled(3, const Complex.zero());
        final same = build(dominant, knownValues, x0: zeros).$1;

        expect(solver, equals(same));
        expect(solver.hashCode, equals(same.hashCode));
        expect(
          solver,
          isNot(equals(build(dominant, knownValues, x0: solution).$1)),
        );
        expect(
          solver,
          isNot(equals(build(dominant, knownValues, maxSteps: 5).$1)),
        );
      });

      test('Converges when the solution has large components', () {
        // Rounding alone changes these components by more than the precision,
        // so the tolerance must be relative to their modulus
        final large = [c(0, 3_000_000_000_000), c(-1_000_000_000_000), c(5)];

        expectComplexVectorClose(
          build(dominant, multiplyComplex(dominant, large)).$1.solve(),
          large,
        );
      });

      test('Converges for weakly dominant irreducible matrices', () {
        final phases = powersOfI(5);
        final matrix = withPhases(poissonMatrix(5), phases);
        final x = [c(1, 1), c(2), c(0, 3), c(-4), c(5, -5)];

        expect(ComplexSystemSolver.isDiagonallyDominant(matrix), isTrue);
        expectComplexVectorClose(
          build(matrix, multiplyComplex(matrix, x)).$1.solve(),
          x,
        );
      });

      test('Starting from the solution, a single step is enough', () {
        final solver = build(
          dominant,
          knownValues,
          x0: solution,
          maxSteps: 1,
        ).$1;

        expectComplexVectorClose(solver.solve(), solution, tolerance: 1e-14);
      });

      test("The result doesn't share memory with x0", () {
        final x0 = List<Complex>.of(solution);

        build(dominant, knownValues, x0: x0).$1.solve()[0] = c(100);
        expect(x0, orderedEquals(solution));
      });

      group('solveWithSteps', () {
        test('The last step is the solution', () {
          final (solver, solveWithSteps) = build(dominant, knownValues);
          final (:steps, :converged) = solveWithSteps();

          expect(converged, isTrue);
          expect(steps.length, greaterThan(1));
          expect(steps.last, orderedEquals(solver.solve()));
        });

        test('Each step continues from the previous one', () {
          final (_, solveWithSteps) = build(dominant, knownValues);
          final steps = solveWithSteps().steps;

          var x0 = List<Complex>.filled(3, const Complex.zero());
          for (final step in steps) {
            final next = build(dominant, knownValues, x0: x0, maxSteps: 1).$2;
            expect(next().steps.single, orderedEquals(step));
            x0 = step;
          }
        });

        test("Doesn't throw when the method doesn't converge", () {
          final limited = build(dominant, knownValues, maxSteps: 3).$2();
          expect(limited.converged, isFalse);
          expect(limited.steps, hasLength(3));

          final diverged = build(divergent, [c(1), c(1)]).$2();
          expect(diverged.converged, isFalse);
          expect(diverged.steps, isNotEmpty);
          expect(diverged.steps.length, lessThan(1000));
          expect(
            diverged.steps
                .expand((step) => step)
                .every((v) => v.real.isFinite && v.imaginary.isFinite),
            isTrue,
          );
        });
      });
    });
  }

  group('Hermitian positive-definite matrices', () {
    // The eigenvalues are 0.2 (twice) and 2.6
    final matrix = complexMatrixOf([
      [c(1), c(0, 0.8), c(0, 0.8)],
      [c(0, -0.8), c(1), c(0.8)],
      [c(0, -0.8), c(0.8), c(1)],
    ]);
    final b = multiplyComplex(matrix, solution);

    test('Jacobi may fail', () {
      expect(matrix.isHermitian(), isTrue);
      expect(
        ComplexJacobiSolver(matrix: matrix, knownValues: b).solve,
        throwsSolverException(),
      );
    });

    test('Gauss-Seidel converges', () {
      final solver = ComplexGaussSeidelSolver(matrix: matrix, knownValues: b);
      expectComplexVectorClose(solver.solve(), solution);
    });

    test('SOR converges for any w in (0, 2)', () {
      for (final w in [0.3, 0.8, 1.0, 1.3, 1.6, 1.9]) {
        final solver = ComplexSORSolver(matrix: matrix, knownValues: b, w: w);
        expectComplexVectorClose(solver.solve(), solution);
      }
    });
  });

  group('Convergence', () {
    // The Jacobi iteration matrix of this system is nilpotent, so its spectral
    // radius is 0, while the one of Gauss-Seidel is 2.
    final jacobiOnly = withPhases(
      matrixOf([
        [1, 2, -2],
        [1, 1, 1],
        [2, 2, 1],
      ]),
      powersOfI(3),
    );
    final x = powersOfI(3);
    final b = multiplyComplex(jacobiOnly, x);

    test('Jacobi converges where Gauss-Seidel diverges', () {
      expectComplexVectorClose(
        ComplexJacobiSolver(matrix: jacobiOnly, knownValues: b).solve(),
        x,
        tolerance: 1e-14,
      );
      expect(
        ComplexGaussSeidelSolver(matrix: jacobiOnly, knownValues: b).solve,
        throwsSolverException('Gauss-Seidel'),
      );
    });

    test('The first steps of each method', () {
      final matrix = complexMatrixOf([
        [c(0, 2), c(2)],
        [c(1), c(4)],
      ]);
      final knownValues = [c(0, 4), c(8)];

      // Jacobi only uses the values of the previous step
      expect(
        ComplexJacobiSolver(
          matrix: matrix,
          knownValues: knownValues,
          maxSteps: 2,
        ).solveWithSteps().steps,
        equals([
          [c(2), c(2)],
          [c(2, 2), c(1.5)],
        ]),
      );
      // Gauss-Seidel also uses the ones already computed in the same step
      expect(
        ComplexGaussSeidelSolver(
          matrix: matrix,
          knownValues: knownValues,
          maxSteps: 2,
        ).solveWithSteps().steps,
        equals([
          [c(2), c(1.5)],
          [c(2, 1.5), c(1.5, -0.375)],
        ]),
      );
      // SOR moves by w times the change of Gauss-Seidel
      expect(
        ComplexSORSolver(
          matrix: matrix,
          knownValues: knownValues,
          w: 0.5,
          maxSteps: 1,
        ).solveWithSteps().steps,
        equals([
          [c(1), c(0.875)],
        ]),
      );
    });

    test('Counts the steps correctly', () {
      // The first step finds the solution and the second one confirms it
      ComplexJacobiSolver build(int maxSteps) => ComplexJacobiSolver(
        matrix: complexMatrixOf([
          [c(0, 1), c(0)],
          [c(0), c(0, 2)],
        ]),
        knownValues: [c(3), c(0, -4)],
        maxSteps: maxSteps,
      );

      expect(build(1).solve, throwsSolverException('within 1 steps'));
      expect(build(2).solve(), orderedEquals([c(0, -3), c(-2)]));
    });

    test('The optimal w is faster than Gauss-Seidel', () {
      // The phases don't change the optimal relaxation factor of the 1D
      // Poisson matrix, which is 2 / (1 + sin(pi / (n + 1)))
      const n = 20;
      final matrix = withPhases(poissonMatrix(n), powersOfI(n));
      final knownValues = powersOfI(n);

      expect(
        ComplexGaussSeidelSolver(
          matrix: matrix,
          knownValues: knownValues,
          maxSteps: 100,
        ).solve,
        throwsSolverException('Gauss-Seidel'),
      );

      final solver = ComplexSORSolver(
        matrix: matrix,
        knownValues: knownValues,
        w: 2 / (1 + sin(pi / (n + 1))),
        maxSteps: 100,
      );
      expectSmallComplexResidual(solver, solver.solve(), tolerance: 1e-9);
    });
  });

  group('Type-specific members', () {
    test('Gauss-Seidel is SOR with w = 1', () {
      final sor = ComplexSORSolver(
        matrix: dominant,
        knownValues: knownValues,
        w: 1,
      );
      final gaussSeidel = ComplexGaussSeidelSolver(
        matrix: dominant,
        knownValues: knownValues,
      );

      expect(sor.solve(), orderedEquals(gaussSeidel.solve()));
    });

    test('The relaxation factor is validated and compared', () {
      ComplexSORSolver build(double w) => ComplexSORSolver(
        matrix: dominant,
        knownValues: knownValues,
        w: w,
      );

      for (final w in [-1.0, 0.0, 2.0, 3.0, double.nan]) {
        expect(() => build(w), throwsSolverException('relaxation'));
      }
      expect(build(1.1), equals(build(1.1)));
      expect(build(1.1), isNot(equals(build(1.2))));
    });

    test('Diagonal dominance', () {
      expect(
        ComplexJacobiSolver(
          matrix: dominant,
          knownValues: knownValues,
        ).isDiagonallyDominant(),
        isTrue,
      );
      expect(
        ComplexSORSolver(
          matrix: divergent,
          knownValues: [c(1), c(1)],
          w: 1,
        ).isDiagonallyDominant(),
        isFalse,
      );
    });
  });
}
