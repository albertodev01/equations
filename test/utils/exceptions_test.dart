import 'package:equations/equations.dart';
import 'package:test/test.dart';

void main() {
  group('Exceptions', () {
    test('Object comparison.', () {
      const complexException = ComplexException('Message');
      const algebraicException = AlgebraicException('Message');
      const nonlinearException = NonlinearException('Message');
      const nonlinearSystemException = NonlinearSystemException('Message');
      const parserException = ExpressionParserException('Message');
      const matrixException = MatrixException('Message');
      const systemException = SystemSolverException('Message');
      const integrationException = NumericalIntegrationException('Message');
      const polyLongDivException = PolynomialLongDivisionException('Message');
      const interpolationException = InterpolationException('Message');
      const odeException = OdeException('Message');

      // Objects comparisons
      expect(
        complexException,
        equals(const ComplexException('Message')),
      );
      expect(
        algebraicException,
        equals(const AlgebraicException('Message')),
      );
      expect(
        nonlinearException,
        equals(const NonlinearException('Message')),
      );
      expect(
        nonlinearSystemException,
        equals(const NonlinearSystemException('Message')),
      );
      expect(
        parserException,
        equals(const ExpressionParserException('Message')),
      );
      expect(
        matrixException,
        equals(const MatrixException('Message')),
      );
      expect(
        systemException,
        equals(const SystemSolverException('Message')),
      );
      expect(
        integrationException,
        equals(const NumericalIntegrationException('Message')),
      );
      expect(
        polyLongDivException,
        equals(const PolynomialLongDivisionException('Message')),
      );
      expect(
        interpolationException,
        equals(const InterpolationException('Message')),
      );
      expect(
        odeException,
        equals(const OdeException('Message')),
      );

      // Checking types
      expect(
        complexException,
        isNot(algebraicException),
      );
      expect(
        algebraicException,
        isNot(nonlinearException),
      );
      expect(
        nonlinearException,
        isNot(parserException),
      );
      expect(
        nonlinearException,
        isNot(nonlinearSystemException),
      );
      expect(
        parserException,
        isNot(matrixException),
      );
      expect(
        matrixException,
        isNot(systemException),
      );
      expect(
        systemException,
        isNot(integrationException),
      );
      expect(
        integrationException,
        isNot(polyLongDivException),
      );
      expect(
        interpolationException,
        isNot(polyLongDivException),
      );
      expect(
        odeException,
        isNot(integrationException),
      );
      expect(
        odeException,
        isNot(nonlinearSystemException),
      );

      // Explicit boolean comparison
      expect(
        complexException == const ComplexException('Message'),
        isTrue,
      );
      expect(
        algebraicException == const AlgebraicException('Message'),
        isTrue,
      );
      expect(
        nonlinearException == const NonlinearException('Message'),
        isTrue,
      );
      expect(
        nonlinearSystemException == const NonlinearSystemException('Message'),
        isTrue,
      );
      expect(
        parserException == const ExpressionParserException('Message'),
        isTrue,
      );
      expect(
        matrixException == const MatrixException('Message'),
        isTrue,
      );
      expect(
        systemException == const SystemSolverException('Message'),
        isTrue,
      );
      expect(
        integrationException == const NumericalIntegrationException('Message'),
        isTrue,
      );
      expect(
        polyLongDivException ==
            const PolynomialLongDivisionException('Message'),
        isTrue,
      );
      expect(
        interpolationException == const InterpolationException('Message'),
        isTrue,
      );
      expect(
        odeException == const OdeException('Message'),
        isTrue,
      );

      // Checking hash codes
      expect(
        complexException.hashCode,
        equals(const ComplexException('Message').hashCode),
      );
      expect(
        algebraicException.hashCode,
        equals(const AlgebraicException('Message').hashCode),
      );
      expect(
        nonlinearException.hashCode,
        equals(const NonlinearException('Message').hashCode),
      );
      expect(
        nonlinearSystemException.hashCode,
        equals(const NonlinearSystemException('Message').hashCode),
      );
      expect(
        parserException.hashCode,
        equals(const ExpressionParserException('Message').hashCode),
      );
      expect(
        matrixException.hashCode,
        equals(const MatrixException('Message').hashCode),
      );
      expect(
        systemException.hashCode,
        equals(const SystemSolverException('Message').hashCode),
      );
      expect(
        integrationException.hashCode,
        equals(const NumericalIntegrationException('Message').hashCode),
      );
      expect(
        polyLongDivException.hashCode,
        equals(const PolynomialLongDivisionException('Message').hashCode),
      );
      expect(
        interpolationException.hashCode,
        equals(const InterpolationException('Message').hashCode),
      );
      expect(
        odeException.hashCode,
        equals(const OdeException('Message').hashCode),
      );

      // Checking messages
      expect(
        algebraicException == const AlgebraicException('Another Message'),
        isFalse,
      );
      expect(
        nonlinearException == const NonlinearException('Another Message'),
        isFalse,
      );
      expect(
        nonlinearSystemException ==
            const NonlinearSystemException('Another Message'),
        isFalse,
      );
      expect(
        parserException == const ExpressionParserException('Another Message'),
        isFalse,
      );
      expect(
        systemException == const SystemSolverException('Another Message'),
        isFalse,
      );
      expect(
        integrationException ==
            const NumericalIntegrationException('Another Message'),
        isFalse,
      );
      expect(
        polyLongDivException ==
            const PolynomialLongDivisionException('Another Message'),
        isFalse,
      );
      expect(
        interpolationException ==
            const InterpolationException('Another Message'),
        isFalse,
      );
      expect(
        odeException == const OdeException('Another Message'),
        isFalse,
      );

      // Checking messages prefixes
      expect(
        complexException.messagePrefix,
        equals('ComplexException'),
      );
      expect(
        algebraicException.messagePrefix,
        equals('AlgebraicException'),
      );
      expect(
        nonlinearException.messagePrefix,
        equals('NonlinearException'),
      );
      expect(
        nonlinearSystemException.messagePrefix,
        equals('NonlinearSystemException'),
      );
      expect(
        parserException.messagePrefix,
        equals('ExpressionParserException'),
      );
      expect(
        systemException.messagePrefix,
        equals('SystemSolverException'),
      );
      expect(
        integrationException.messagePrefix,
        equals('NumericalIntegrationException'),
      );
      expect(
        polyLongDivException.messagePrefix,
        equals('PolynomialLongDivisionException'),
      );
      expect(
        interpolationException.messagePrefix,
        equals('InterpolationException'),
      );
      expect(
        odeException.messagePrefix,
        equals('OdeException'),
      );
    });

    test('ComplexException toString()', () {
      const exception = ComplexException('Exception message');

      expect(
        exception.message,
        equals('Exception message'),
      );
      expect(
        '$exception',
        equals('ComplexException: Exception message'),
      );
    });

    test('AlgebraicException toString()', () {
      const exception = AlgebraicException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('AlgebraicException: Exception message'),
      );
    });

    test('NonlinearException toString()', () {
      const exception = NonlinearException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('NonlinearException: Exception message'),
      );
    });

    test(
      'ExpressionParserException toString()',
      () {
        const exception = ExpressionParserException('Exception message');

        expect(exception.message, 'Exception message');
        expect(
          '$exception',
          equals('ExpressionParserException: Exception message'),
        );
      },
    );

    test('MatrixException toString()', () {
      const exception = MatrixException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('MatrixException: Exception message'),
      );
    });

    test('SystemSolverException toString()', () {
      const exception = SystemSolverException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('SystemSolverException: Exception message'),
      );
    });

    test(
      'NumericalIntegrationException toString()',
      () {
        const exception = NumericalIntegrationException('Exception message');

        expect(exception.message, 'Exception message');
        expect(
          '$exception',
          equals('NumericalIntegrationException: Exception message'),
        );
      },
    );

    test(
      'PolynomialLongDivisionException toString()',
      () {
        const exception = PolynomialLongDivisionException('Exception message');

        expect(exception.message, 'Exception message');
        expect(
          '$exception',
          equals('PolynomialLongDivisionException: Exception message'),
        );
      },
    );

    test('InterpolationException toString()', () {
      const exception = InterpolationException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('InterpolationException: Exception message'),
      );
    });

    test('OdeException toString()', () {
      const exception = OdeException('Exception message');

      expect(exception.message, 'Exception message');
      expect(
        '$exception',
        equals('OdeException: Exception message'),
      );
    });
  });
}
