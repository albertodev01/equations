import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:equations/src/nonlinear_system/utils/nonlinear_system_utils.dart';
import 'package:test/test.dart';

import '../../double_approximation_matcher.dart';

void main() {
  group('euclideanNorm', () {
    test('Computes the Euclidean norm', () {
      expect(NonLinearSystemUtils.euclideanNorm([3, 4]), equals(5));
      expect(NonLinearSystemUtils.euclideanNorm([-2]), equals(2));
      expect(NonLinearSystemUtils.euclideanNorm([1, 2, 2]), equals(3));
      expect(NonLinearSystemUtils.euclideanNorm([0, 0, 0]), equals(0));
    });
  });

  group('sameItems', () {
    test('Compares lists item by item', () {
      expect(NonLinearSystemUtils.sameItems([1, 2], [1, 2]), isTrue);
      expect(NonLinearSystemUtils.sameItems(['x', 'y'], ['x', 'y']), isTrue);
      expect(NonLinearSystemUtils.sameItems(<int>[], <int>[]), isTrue);
      expect(NonLinearSystemUtils.sameItems([1, 2], [2, 1]), isFalse);
      expect(NonLinearSystemUtils.sameItems([1, 2], [1, 2, 3]), isFalse);
    });
  });

  group('newtonDirection', () {
    test('Solves J * d = -F', () {
      // J = [[2, 1], [1, 3]], F = [3, 5] -> d = [-0.8, -1.4]
      final direction = NonLinearSystemUtils.newtonDirection(
        jacobian: RealMatrix.fromData(
          rows: 2,
          columns: 2,
          data: [
            [2, 1],
            [1, 3],
          ],
        ),
        values: [3, 5],
        point: [0, 0],
      );

      expect(direction[0], const MoreOrLessEquals(-0.8));
      expect(direction[1], const MoreOrLessEquals(-1.4));
    });

    test('Throws when the Jacobian matrix is singular', () {
      expect(
        () => NonLinearSystemUtils.newtonDirection(
          jacobian: RealMatrix.fromData(
            rows: 2,
            columns: 2,
            data: [
              [1, 2],
              [2, 4],
            ],
          ),
          values: [1, 1],
          point: [0, 0],
        ),
        throwsA(isA<NonlinearSystemException>()),
      );
    });

    test('Throws when the Jacobian matrix is not finite', () {
      for (final value in [double.nan, double.infinity]) {
        expect(
          () => NonLinearSystemUtils.newtonDirection(
            jacobian: RealMatrix.fromData(
              rows: 2,
              columns: 2,
              data: [
                [1, value],
                [0, 1],
              ],
            ),
            values: [1, 1],
            point: [0, 0],
          ),
          throwsA(isA<NonlinearSystemException>()),
        );
      }
    });
  });

  group('backtrackingLineSearch', () {
    test('The full step is accepted when it reduces the norm enough', () {
      // F(x) = x - 1 at x = 3: the Newton direction reaches the root
      final step = NonLinearSystemUtils.backtrackingLineSearch(
        function: (p) => [p[0] - 1],
        point: [3],
        values: [2],
        direction: [-2],
      )!;

      expect(step.stepLength, equals(1));
      expect(step.point, orderedEquals([1.0]));
      expect(step.values, orderedEquals([0.0]));
    });

    test('A shorter step is used when the full step is too long', () {
      // F(x) = atan(x) at x = 2: the full Newton step overshoots the root and
      // it increases |F|
      const x = 2.0;
      final values = [math.atan(x)];
      final direction = [-math.atan(x) * (1 + x * x)];
      expect((x + direction[0]).abs(), greaterThan(x));

      final step = NonLinearSystemUtils.backtrackingLineSearch(
        function: (p) => [math.atan(p[0])],
        point: [x],
        values: values,
        direction: direction,
      )!;

      // The quadratic model keeps the step between 0.1 and 0.5
      expect(step.stepLength, lessThanOrEqualTo(0.5));
      expect(step.stepLength, greaterThanOrEqualTo(0.1));
      expect(step.point.single, equals(x + step.stepLength * direction[0]));
      expect(step.values.single, equals(math.atan(step.point.single)));
      expect(step.values.single.abs(), lessThan(values.single.abs()));
    });

    test('The step is halved where the function is not finite', () {
      // F(x) = log(x) at x = 3: the full Newton step reaches a negative x
      const x = 3.0;
      final direction = [-math.log(x) * x];

      final step = NonLinearSystemUtils.backtrackingLineSearch(
        function: (p) => [math.log(p[0])],
        point: [x],
        values: [math.log(x)],
        direction: direction,
      )!;

      expect(step.stepLength, equals(0.5));
      expect(step.point.single, equals(x + 0.5 * direction.single));
    });

    test('Returns null when no step reduces the norm', () {
      // F(x) = x at x = 1, but the direction moves away from the root
      final step = NonLinearSystemUtils.backtrackingLineSearch(
        function: (p) => [p[0]],
        point: [1],
        values: [1],
        direction: [1],
      );

      expect(step, isNull);
    });

    test('The point is not modified', () {
      final point = [3.0];

      NonLinearSystemUtils.backtrackingLineSearch(
        function: (p) => [p[0] - 1],
        point: point,
        values: [2],
        direction: [-2],
      );

      expect(point, orderedEquals([3.0]));
    });
  });
}
