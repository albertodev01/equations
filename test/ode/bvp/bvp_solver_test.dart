import 'package:equations/equations.dart';
import 'package:test/test.dart';

void main() {
  group('BvpSolver', () {
    final solver = ShootingMethod(
      equations: ['v', '-y'],
      variables: ['y', 'v'],
      startValues: [0, null],
      endValues: [1, null],
      start: 0,
      end: 2,
    );

    test('Properties', () {
      expect(solver.equations, orderedEquals(['v', '-y']));
      expect(solver.variables, orderedEquals(['y', 'v']));
      expect(solver.startValues, orderedEquals([0, null]));
      expect(solver.endValues, orderedEquals([1, null]));
      expect(solver.start, isZero);
      expect(solver.end, equals(2));
      expect(solver.timeVariable, equals('t'));
    });

    test('Properties are unmodifiable copies', () {
      final equations = ['v', '-y'];
      final startValues = <double?>[0, null];
      final copy = ShootingMethod(
        equations: equations,
        variables: ['y', 'v'],
        startValues: startValues,
        endValues: [1, null],
        start: 0,
        end: 2,
      );

      equations[0] = 'y';
      startValues[0] = 5;

      expect(copy.equations.first, equals('v'));
      expect(copy.startValues.first, isZero);
      expect(() => copy.equations.add('y'), throwsUnsupportedError);
      expect(() => copy.startValues[1] = 1, throwsUnsupportedError);
      expect(() => copy.endValues[1] = 1, throwsUnsupportedError);
    });

    test('Object comparison', () {
      ShootingMethod create({
        List<double?> startValues = const [0, null],
        List<double?> endValues = const [1, null],
        double end = 2,
        String timeVariable = 't',
      }) => ShootingMethod(
        equations: ['v', '-y'],
        variables: ['y', 'v'],
        startValues: startValues,
        endValues: endValues,
        start: 0,
        end: end,
        timeVariable: timeVariable,
      );

      expect(solver, equals(create()));
      expect(solver.hashCode, equals(create().hashCode));
      expect(solver, isNot(create(startValues: [1, null])));
      expect(
        solver,
        isNot(create(startValues: [null, 0], endValues: [1, null])),
      );
      expect(solver, isNot(create(endValues: [2, null])));
      expect(solver, isNot(create(end: 3)));
      expect(solver, isNot(create(timeVariable: 's')));
    });

    test('Making sure that toString works properly', () {
      expect(
        '$solver',
        equals('d(y, v)/dt = [v, -y], y(0.0) = 0.0, y(2.0) = 1.0'),
      );
      expect(
        '${ShootingMethod(
          equations: ['v', '6*x'],
          variables: ['y', 'v'],
          startValues: [null, null],
          endValues: [1, 3],
          start: 0,
          end: 1,
          timeVariable: 'x',
        )}',
        equals('d(y, v)/dx = [v, 6*x], y(1.0) = 1.0, v(1.0) = 3.0'),
      );
    });
  });

  group('BvpSolver validation', () {
    Matcher throwsOdeException(String message) => throwsA(
      isA<OdeException>().having(
        (exception) => exception.message,
        'message',
        startsWith(message),
      ),
    );

    ShootingMethod create({
      List<String> equations = const ['v', '-y'],
      List<String> variables = const ['y', 'v'],
      List<double?> startValues = const [0, null],
      List<double?> endValues = const [1, null],
      double start = 0,
      double end = 1,
      String timeVariable = 't',
    }) => ShootingMethod(
      equations: equations,
      variables: variables,
      startValues: startValues,
      endValues: endValues,
      start: start,
      end: end,
      timeVariable: timeVariable,
    );

    test('The equations must not be empty', () {
      expect(
        () => create(
          equations: [],
          variables: [],
          startValues: [],
          endValues: [],
        ),
        throwsOdeException('There must be at least one equation.'),
      );
    });

    test('There must be one equation per variable', () {
      expect(
        () => create(equations: ['v']),
        throwsOdeException('The number of equations (1) must be equal'),
      );
    });

    test('The equations must be valid', () {
      expect(
        () => create(equations: ['v', '-z']),
        throwsOdeException("The equation '-z' cannot be parsed."),
      );
    });

    test('The variables and the time variable must be valid', () {
      expect(
        () => create(variables: ['y', 't']),
        throwsA(isA<ExpressionParserException>()),
      );
      expect(
        () => create(timeVariable: '2t'),
        throwsA(isA<ExpressionParserException>()),
      );
    });

    test('There must be a start value and an end value per variable', () {
      expect(
        () => create(startValues: [0]),
        throwsOdeException('There must be 2 start values and end values'),
      );
      expect(
        () => create(endValues: [1, null, null]),
        throwsOdeException('There must be 2 start values and end values'),
      );
    });

    test('The known values must be finite', () {
      for (final value in [double.nan, double.infinity]) {
        expect(
          () => create(startValues: [value, null]),
          throwsOdeException('The start values and the end values must be'),
        );
        expect(
          () => create(endValues: [value, null]),
          throwsOdeException('The start values and the end values must be'),
        );
      }
    });

    test('There must be one boundary condition per variable', () {
      expect(
        () => create(endValues: [null, null]),
        throwsOdeException('There must be 2 boundary conditions'),
      );
      expect(
        () => create(endValues: [1, 0]),
        throwsOdeException('There must be 2 boundary conditions'),
      );
      expect(
        () => create(startValues: [0, 1]),
        throwsOdeException('There must be 2 boundary conditions'),
      );
    });

    test('The start and the end must be finite and different', () {
      expect(
        () => create(start: double.nan),
        throwsOdeException('The start and the end must be finite.'),
      );
      expect(
        () => create(end: double.infinity),
        throwsOdeException('The start and the end must be finite.'),
      );
      expect(
        () => create(end: 0),
        throwsOdeException('The start and the end must be different.'),
      );
    });
  });
}
