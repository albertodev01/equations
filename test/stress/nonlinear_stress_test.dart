import 'dart:math' as math;

import 'package:equations/equations.dart';
import 'package:test/test.dart';

import 'stress_utils.dart';

void main() {
  // Each function has a single root in the interval
  final problems =
      <({String function, double root, double lower, double upper})>[
        (function: 'x^3-2', root: math.pow(2, 1 / 3) * 1.0, lower: 0, upper: 3),
        (function: 'cos(x)-x', root: 0.7390851332151607, lower: 0, upper: 2),
        (function: 'e^x-5', root: math.log(5), lower: 0, upper: 3),
        (function: 'ln(x)-1', root: math.e, lower: 1, upper: 5),
        (function: 'x-1e6', root: 1e6, lower: 0, upper: 3e6),
        (function: '1e-8*(x-3)', root: 3, lower: 0, upper: 10),
        (function: '1e8*(x-3)', root: 3, lower: 0, upper: 10),
        (function: 'atan(x-2)', root: 2, lower: -10, upper: 20),
        (function: '(x-1)^3', root: 1, lower: 0, upper: 3),
        (function: '1/(x-5)+1', root: 4, lower: 3, upper: 4.9),
        (function: 'e^(-x)-1e-6', root: 6 * math.ln10, lower: 0, upper: 30),
        (function: 'sqrt(x)-1000', root: 1e6, lower: 0, upper: 1e7),
      ];

  final methods = <String, NonLinear Function(String, double, double)>{
    'Bisection': (function, a, b) =>
        Bisection(function: function, a: a, b: b, maxSteps: 200),
    'Brent': (function, a, b) =>
        Brent(function: function, a: a, b: b, maxSteps: 200),
    'RegulaFalsi': (function, a, b) =>
        RegulaFalsi(function: function, a: a, b: b, maxSteps: 500),
    'Ridders': (function, a, b) =>
        Ridders(function: function, a: a, b: b, maxSteps: 200),
  };

  for (final MapEntry(key: name, value: build) in methods.entries) {
    test('$name converges in random brackets, given in any order', () {
      final generator = Generator(1);
      for (final (:function, :root, :lower, :upper) in problems) {
        for (var i = 0; i < 50; ++i) {
          final left = generator.uniform(lower, root - (root - lower) / 100);
          final right = generator.uniform(root + (upper - root) / 100, upper);
          final (a, b) = generator.boolean() ? (left, right) : (right, left);

          final solver = build(function, a, b);
          final status = solver.solveWithStatus();
          final reason = '$function on [$a, $b] gives ${status.guesses}';

          expect(status.converged, isTrue, reason: reason);
          expect(
            status.guesses.last,
            closeTo(root, 1e-9 * math.max(1, root)),
            reason: reason,
          );
          expect(
            status.guesses,
            everyElement(inInclusiveRange(left, right)),
            reason: reason,
          );
          expect(solver.solve().guesses, equals(status.guesses));
        }
      }
    });
  }

  test('Newton never reports a wrong root', () {
    final generator = Generator(2);
    for (final (:function, :root, :lower, :upper) in problems) {
      for (var i = 0; i < 50; ++i) {
        final x0 = generator.uniform(lower, upper);
        try {
          final status = Newton(
            function: function,
            x0: x0,
            maxSteps: 200,
          ).solveWithStatus();

          if (status.converged) {
            expect(
              status.guesses.last,
              closeTo(root, 1e-8 * math.max(1, root)),
              reason: '$function from $x0',
            );
          }
        } on NonlinearException {
          // The method can leave the domain of the function
        }
      }
    }
  });
}
