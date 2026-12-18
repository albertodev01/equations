import 'package:equations/equations.dart';
import 'package:test/test.dart';

/// A solver that makes a single step of Euler's method, used to test the
/// behavior shared by all [OdeSolver] types.
final class _SingleStepSolver extends OdeSolver {
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
    super.start = 0,
    super.end = 1,
    super.timeVariable,
  });

  @override
  OdeSolution solve() {
    final slopes = evaluateOn(start, initialValues);
    final step = end - start;

    return OdeSolution(
      times: [start, end],
      values: [
        initialValues,
        List.generate(
          initialValues.length,
          (i) => initialValues[i] + step * slopes[i],
        ),
      ],
      derivatives: [slopes, slopes],
      evaluations: 1,
    );
  }
}

/// Another solver type, used to check that solvers of different types are not
/// equal.
final class _OtherSolver extends OdeSolver {
  new({
    required super.equations,
    required super.variables,
    required super.initialValues,
  }) : super(start: 0, end: 1);

  @override
  OdeSolution solve() => OdeSolution(
    times: [start, end],
    values: [initialValues, initialValues],
    derivatives: [initialValues, initialValues],
    evaluations: 0,
  );
}

void main() {
  group('OdeSolver', () {
    test('Smoke test', () {
      final solver = _SingleStepSolver(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
        end: 0.5,
      );

      expect(solver.equations, orderedEquals(['v', '-x']));
      expect(solver.variables, orderedEquals(['x', 'v']));
      expect(solver.initialValues, orderedEquals([1.0, 0.0]));
      expect(solver.start, isZero);
      expect(solver.end, equals(0.5));
      expect(solver.timeVariable, equals('t'));

      final OdeSolution(:times, :values, :evaluations) = solver.solve();

      expect(times, orderedEquals([0.0, 0.5]));
      expect(values.first, orderedEquals([1.0, 0.0]));
      expect(values.last, orderedEquals([1.0, -0.5]));
      expect(evaluations, equals(1));
    });

    test('Evaluates the equations', () {
      final solver = _SingleStepSolver(
        equations: ['x*y + t', 't^2 - y'],
        variables: ['x', 'y'],
        initialValues: [0, 0],
      );

      expect(solver.evaluateOn(2, [3, 4]), orderedEquals([14.0, 0.0]));
      expect(solver.evaluateOn(-1, [0, 0]), orderedEquals([-1.0, 1.0]));

      expect(
        () => solver.evaluateOn(0, [1]),
        throwsA(isA<ExpressionParserException>()),
      );
      expect(
        () => solver.evaluateOn(0, [1, 2, 3]),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('Equations that do not depend on every variable', () {
      final solver = _SingleStepSolver(
        equations: ['2', 'cos(t)'],
        variables: ['a', 'b'],
        initialValues: [0, 0],
      );

      expect(solver.evaluateOn(0, [5, 5]), orderedEquals([2.0, 1.0]));
    });

    test('Custom time variable', () {
      final solver = _SingleStepSolver(
        equations: ['x*y'],
        variables: ['y'],
        initialValues: [1],
        timeVariable: 'x',
      );

      expect(solver.timeVariable, equals('x'));
      expect(solver.evaluateOn(3, [2]), orderedEquals([6.0]));
      expect('$solver', equals('d(y)/dx = [x*y]'));

      // The time variable is no longer 't', so 't' is an unknown name
      expect(
        () => _SingleStepSolver(
          equations: ['t*y'],
          variables: ['y'],
          initialValues: [1],
          timeVariable: 'x',
        ),
        throwsA(isA<OdeException>()),
      );
    });

    test('The end can be smaller than the start', () {
      final solver = _SingleStepSolver(
        equations: ['1'],
        variables: ['y'],
        initialValues: [0],
        start: 2,
        end: -1,
      );

      expect(solver.start, equals(2));
      expect(solver.end, equals(-1));
      expect(solver.solve().values.last, orderedEquals([-3.0]));
    });

    test('Properties are unmodifiable copies', () {
      final equations = ['x', 'y'];
      final variables = ['x', 'y'];
      final initialValues = [0.0, 0.0];

      final solver = _SingleStepSolver(
        equations: equations,
        variables: variables,
        initialValues: initialValues,
      );

      equations[0] = 'y';
      variables[0] = 'z';
      initialValues[0] = 5;

      expect(solver.equations, orderedEquals(['x', 'y']));
      expect(solver.variables, orderedEquals(['x', 'y']));
      expect(solver.initialValues, orderedEquals([0.0, 0.0]));

      expect(() => solver.equations.add('x'), throwsUnsupportedError);
      expect(() => solver.variables.add('z'), throwsUnsupportedError);
      expect(() => solver.initialValues.add(1), throwsUnsupportedError);
    });

    test('Object comparison', () {
      _SingleStepSolver solver({
        List<String> equations = const ['v', '-x'],
        List<String> variables = const ['x', 'v'],
        List<double> initialValues = const [1, 0],
        double start = 0,
        double end = 1,
        String timeVariable = 't',
      }) => _SingleStepSolver(
        equations: equations,
        variables: variables,
        initialValues: initialValues,
        start: start,
        end: end,
        timeVariable: timeVariable,
      );

      final a = solver();
      final b = solver();

      expect(a, equals(b));
      expect(a == a, isTrue);
      expect(a.hashCode, equals(b.hashCode));

      expect(a, isNot(solver(equations: ['v', 'x'])));
      expect(a, isNot(solver(variables: ['v', 'x'])));
      expect(a, isNot(solver(initialValues: [1, 1])));
      expect(a, isNot(solver(start: -1)));
      expect(a, isNot(solver(end: 2)));
      expect(a, isNot(solver(timeVariable: 's')));
      expect(
        a,
        isNot(
          _OtherSolver(
            equations: ['v', '-x'],
            variables: ['x', 'v'],
            initialValues: [1, 0],
          ),
        ),
      );
      expect(a == Object(), isFalse);
    });

    test('Making sure that toString works properly', () {
      final solver = _SingleStepSolver(
        equations: ['v', '-x'],
        variables: ['x', 'v'],
        initialValues: [1, 0],
      );

      expect('$solver', equals('d(x, v)/dt = [v, -x]'));
    });
  });

  group('OdeSolver validation', () {
    void expectThrows(
      Object Function() create, {
      Matcher matcher = const TypeMatcher<OdeException>(),
    }) => expect(create, throwsA(matcher));

    test('The equations must not be empty', () {
      expectThrows(
        () => _SingleStepSolver(
          equations: [],
          variables: ['y'],
          initialValues: [0],
        ),
      );
    });

    test('There must be one equation per variable', () {
      expectThrows(
        () => _SingleStepSolver(
          equations: ['x'],
          variables: ['x', 'y'],
          initialValues: [0, 0],
        ),
      );
      expectThrows(
        () => _SingleStepSolver(
          equations: ['x', '-x'],
          variables: ['x'],
          initialValues: [0],
        ),
      );
    });

    test('The equations must be valid', () {
      for (final equation in ['x + z', '3x - 1', 'x +', 'foo(t)', 's']) {
        expectThrows(
          () => _SingleStepSolver(
            equations: ['x - y', equation],
            variables: ['x', 'y'],
            initialValues: [0, 0],
          ),
        );
      }
    });

    test('The variables must be valid', () {
      for (final variables in [
        ['x', 'x'],
        ['x', 'pi'],
        ['x', '2y'],
        ['x', 't'],
      ]) {
        expectThrows(
          () => _SingleStepSolver(
            equations: ['1', '1'],
            variables: variables,
            initialValues: [0, 0],
          ),
          matcher: isA<ExpressionParserException>(),
        );
      }
    });

    test('The time variable must be valid', () {
      for (final timeVariable in ['', '1t', 'e', 'sin', 'y']) {
        expectThrows(
          () => _SingleStepSolver(
            equations: ['1'],
            variables: ['y'],
            initialValues: [0],
            timeVariable: timeVariable,
          ),
          matcher: isA<ExpressionParserException>(),
        );
      }
    });

    test('There must be one finite initial value per variable', () {
      expectThrows(
        () => _SingleStepSolver(
          equations: ['y', 'x'],
          variables: ['x', 'y'],
          initialValues: [0],
        ),
      );
      expectThrows(
        () => _SingleStepSolver(
          equations: ['y', 'x'],
          variables: ['x', 'y'],
          initialValues: [0, 0, 0],
        ),
      );

      for (final value in [double.nan, double.infinity]) {
        expectThrows(
          () => _SingleStepSolver(
            equations: ['y', 'x'],
            variables: ['x', 'y'],
            initialValues: [0, value],
          ),
        );
      }
    });

    test('The start and the end must be finite', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expectThrows(
          () => _SingleStepSolver(
            equations: ['1'],
            variables: ['y'],
            initialValues: [0],
            start: value,
          ),
        );
        expectThrows(
          () => _SingleStepSolver(
            equations: ['1'],
            variables: ['y'],
            initialValues: [0],
            end: value,
          ),
        );
      }
    });

    test('The start and the end must be different', () {
      expectThrows(
        () => _SingleStepSolver(
          equations: ['1'],
          variables: ['y'],
          initialValues: [0],
          start: 3,
          end: 3,
        ),
      );
    });
  });
}
