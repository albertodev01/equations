import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

void main() {
  test('Real and complex solvers find the same integer solution', () {
    final generator = Generator(1);
    for (var i = 0; i < 800; ++i) {
      // B^T * B is symmetric. A dominant diagonal makes it positive-definite
      // and all the iterative methods converge.
      final n = generator.integer(1, 7);
      final b = realMatrix(
        generator.table(n, n, () => generator.integer(-3, 3).toDouble()),
      );
      final items = (b.transpose() * b).toListOfList();
      for (var r = 0; r < n; ++r) {
        items[r][r] = 1 + items[r].fold(0, (sum, value) => sum + value.abs());
      }

      final matrix = realMatrix(items);
      final solution = List<double>.generate(
        n,
        (_) => generator.integer(-9, 9).toDouble(),
      );
      final knownValues =
          (matrix *
                  RealMatrix.fromFlattenedData(
                    rows: n,
                    columns: 1,
                    data: solution,
                  ))
              .toList();
      final w = generator.uniform(0.5, 1.5);

      final solvers = <SystemSolver>[
        GaussianElimination(matrix: matrix, knownValues: knownValues),
        LUSolver(matrix: matrix, knownValues: knownValues),
        CholeskySolver(matrix: matrix, knownValues: knownValues),
        JacobiSolver(matrix: matrix, knownValues: knownValues),
        GaussSeidelSolver(matrix: matrix, knownValues: knownValues),
        SORSolver(matrix: matrix, knownValues: knownValues, w: w),
      ];
      for (final solver in solvers) {
        final actual = solver.solve();
        for (var k = 0; k < n; ++k) {
          expect(
            actual[k],
            closeTo(solution[k], 1e-7),
            reason: '${solver.toStringAugmented()} with w = $w',
          );
        }
      }

      final complex = complexMatrix(
        items.map((row) => row.map(Complex.fromReal).toList()).toList(),
      );
      final complexValues = knownValues.map(Complex.fromReal).toList();
      final complexSolvers = <ComplexSystemSolver>[
        ComplexGaussianElimination(matrix: complex, knownValues: complexValues),
        ComplexLUSolver(matrix: complex, knownValues: complexValues),
        ComplexCholeskySolver(matrix: complex, knownValues: complexValues),
        ComplexJacobiSolver(matrix: complex, knownValues: complexValues),
        ComplexGaussSeidelSolver(matrix: complex, knownValues: complexValues),
        ComplexSORSolver(matrix: complex, knownValues: complexValues, w: w),
      ];
      for (final solver in complexSolvers) {
        final actual = solver.solve();
        for (var k = 0; k < n; ++k) {
          expect(
            (actual[k] - Complex.fromReal(solution[k])).abs(),
            lessThan(1e-7),
            reason: '${solver.toStringAugmented()} with w = $w',
          );
        }
      }
    }
  });

  test('Direct solvers have a tiny residual on complex systems', () {
    final generator = Generator(2);
    for (var i = 0; i < 1000; ++i) {
      final n = generator.integer(1, 7);
      final matrix = complexMatrix(
        generator.table(n, n, () => generator.complex(1)),
      );
      final knownValues = List<Complex>.generate(
        n,
        (_) => generator.complex(1),
      );

      // Not all the random matrices are far from being singular, so the
      // residual is relative to the solution.
      for (final solver in <ComplexSystemSolver>[
        ComplexGaussianElimination(matrix: matrix, knownValues: knownValues),
        ComplexLUSolver(matrix: matrix, knownValues: knownValues),
      ]) {
        final solution = solver.solve();
        expect(
          solver.computeResidualNorm(solution) / (1 + largestModulus(solution)),
          lessThan(1e-12),
          reason: solver.toStringAugmented(),
        );
      }
    }
  });

  test('Nonlinear solvers never report a wrong solution', () {
    // From a random guess the methods can throw or reach the maximum number of
    // steps. When they claim to have converged, it has to be true.
    final systems = <(List<String>, List<double>)>[
      (['x^2+y^2-25', 'x*y-12'], [4, 3]),
      (['e^x-y', 'x+y-1'], [0, 1]),
      (['x^3-y-6', 'y^2-x-2'], [2, 2]),
      (['10*(y-x^2)', '1-x'], [1, 1]),
    ];
    final generator = Generator(3);

    for (final (functions, solution) in systems) {
      for (var i = 0; i < 100; ++i) {
        final initialGuess = solution
            .map((value) => value + generator.uniform(-1.5, 1.5))
            .toList();
        final solvers = <NonLinearSystem>[
          NewtonSystem(
            functions: functions,
            variables: ['x', 'y'],
            initialGuess: initialGuess,
          ),
          Broyden(
            functions: functions,
            variables: ['x', 'y'],
            initialGuess: initialGuess,
          ),
          LevenbergMarquardt(
            functions: functions,
            variables: ['x', 'y'],
            initialGuess: initialGuess,
          ),
        ];

        for (final solver in solvers) {
          final NonLinearSystemResult result;
          try {
            result = solver.solve();
          } on NonlinearSystemException {
            continue;
          }

          if (result.converged) {
            expect(
              largest(solver.evaluateOn(result.solution)),
              lessThan(1e-8),
              reason: '${solver.runtimeType} on $solver from $initialGuess',
            );
          }
        }
      }
    }
  });
}
