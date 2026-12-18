import 'package:equations/equations.dart';
import 'package:equations/src/ode/utils/implicit_utils.dart';
import 'package:test/test.dart';

import '../ode_test_utils.dart';

void main() {
  group('odeJacobian', () {
    test('Partial derivatives with respect to the variables', () {
      // f(t, x, y) = (t * x * y, x^2 + 3y), whose Jacobian is
      // | t*y  t*x |
      // | 2x   3   |
      var evaluations = 0;
      final jacobian = odeJacobian(
        function: (time, values) {
          evaluations++;
          final [x, y] = values;

          return [time * x * y, x * x + 3 * y];
        },
        time: 2,
        values: [1, 5],
      );

      expect(evaluations, equals(4));
      expect(jacobian.rowCount, equals(2));
      expect(jacobian.columnCount, equals(2));
      expectValues(jacobian.flattenData, [10, 2, 2, 3], precision: 1e-8);
    });
  });

  group('shiftedJacobianSolver', () {
    final jacobian = RealMatrix.fromData(
      rows: 2,
      columns: 2,
      data: [
        [1, 2],
        [3, 4],
      ],
    );

    test('Solves (I - factor * J) * x = b', () {
      // I - 0.5 * J = [[0.5, -1], [-1.5, -1]], and x = (2, 1) gives b
      final solve = shiftedJacobianSolver(jacobian: jacobian, factor: 0.5);

      expect(solve, isNotNull);
      expectValues(solve!([0, -4]), [2, 1]);
      expectValues(solve([0.5, -1.5]), [1, 0]);
    });

    test('Returns null when the matrix is singular', () {
      // I - 1 * I is the zero matrix
      expect(
        shiftedJacobianSolver(
          jacobian: RealMatrix.diagonal(rows: 2, columns: 2, diagonalValue: 1),
          factor: 1,
        ),
        isNull,
      );
    });

    test('Returns null when the matrix is not finite', () {
      expect(
        shiftedJacobianSolver(
          jacobian: RealMatrix.fromData(
            rows: 1,
            columns: 1,
            data: [
              [double.nan],
            ],
          ),
          factor: 1,
        ),
        isNull,
      );
    });
  });
}
