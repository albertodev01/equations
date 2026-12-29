import 'dart:math' as math;

import 'package:equations/equations.dart';

/// Returns the largest absolute value in [values], or `0` if [values] is
/// empty.
///
/// Direct solvers multiply this value by their `precision` to get a tolerance
/// that is relative to the size of the matrix entries.
double maxAbsValue(Iterable<double> values) =>
    values.fold(0, (maxValue, value) => math.max(maxValue, value.abs()));

/// Returns whether [a] and [b] have the same length and the same values in
/// the same order.
bool sameValues<T>(List<T> a, List<T> b) {
  if (a.length != b.length) {
    return false;
  }

  for (var i = 0; i < a.length; ++i) {
    if (a[i] != b[i]) {
      return false;
    }
  }

  return true;
}

/// Returns whether both the real and the imaginary part of [value] are finite.
bool isFiniteComplex(Complex value) =>
    value.real.isFinite && value.imaginary.isFinite;

/// Validates the inputs shared by the iterative solvers. The [zero] and
/// [isFinite] parameters depend on the type of the elements, which can be
/// [double] or [Complex].
///
/// Throws a [SystemSolverException] if:
///
///  - the length of [x0] is not the size of the (square) [matrix];
///  - [x0] contains NaN or infinite values;
///  - [maxSteps] is smaller than 1;
///  - an element on the main diagonal of [matrix] is zero, because every
///    iteration divides by the diagonal elements.
void validateIterativeSolver<T>({
  required Matrix<T> matrix,
  required List<T> x0,
  required int maxSteps,
  required T zero,
  required bool Function(T value) isFinite,
}) {
  if (x0.length != matrix.rowCount) {
    throw const SystemSolverException(
      'The length of the initial guess x0 must match the size of the matrix.',
    );
  }

  if (!x0.every(isFinite)) {
    throw const SystemSolverException(
      'The initial guess x0 must contain only finite values.',
    );
  }

  if (maxSteps < 1) {
    throw const SystemSolverException('The maxSteps value must be at least 1.');
  }

  for (var i = 0; i < matrix.rowCount; ++i) {
    if (matrix(i, i) == zero) {
      throw const SystemSolverException(
        'The matrix has a zero on its main diagonal, so the iterative method '
        'cannot be used.',
      );
    }
  }
}

/// Computes one step of an iterative method. The function replaces the values
/// of [x] with the new ones and returns:
///
///  - `maxChange`: the largest change of a component;
///  - `maxValue`: the largest absolute value of a component after the step.
typedef IterationStep<T> = ({double maxChange, double maxValue}) Function(
  List<T> x,
);

/// The reason why an iterative method stopped.
enum _IterationOutcome {
  /// The required precision was reached.
  converged,

  /// The solution is no longer finite.
  diverged,

  /// The maximum number of steps was reached before converging.
  maxStepsReached,
}

/// The loop shared by all the iterative solvers. It calls [step] on [x], which
/// is updated in place, until the method converges, diverges or reaches
/// [maxSteps].
///
/// The method has converged when `maxChange <= precision * max(1, maxValue)`.
/// The tolerance is absolute when the solution is small and relative when it
/// is large, so solutions with large components (where rounding alone makes
/// components change by more than [precision]) can still converge.
///
/// If given, [onStep] is called after each step, except the one that made the
/// method diverge.
_IterationOutcome _iterate<T>({
  required List<T> x,
  required IterationStep<T> step,
  required double precision,
  required int maxSteps,
  void Function(List<T> x)? onStep,
}) {
  for (var i = 0; i < maxSteps; ++i) {
    final (:maxChange, :maxValue) = step(x);

    if (!maxChange.isFinite || !maxValue.isFinite) {
      return .diverged;
    }

    onStep?.call(x);

    if (maxChange <= precision * math.max(1, maxValue)) {
      return .converged;
    }
  }

  return .maxStepsReached;
}

/// Runs an iterative method from [x0] and returns the solution.
///
/// Throws a [SystemSolverException] if the method diverges or doesn't converge
/// within [maxSteps] steps. [methodName] is used in the error messages.
List<T> iterativeSolution<T>({
  required List<T> x0,
  required IterationStep<T> step,
  required double precision,
  required int maxSteps,
  required String methodName,
}) {
  final x = List<T>.of(x0, growable: false);
  final outcome = _iterate(
    x: x,
    step: step,
    precision: precision,
    maxSteps: maxSteps,
  );

  return switch (outcome) {
    .converged => x,
    .diverged => throw SystemSolverException(
      'The $methodName diverged: the solution is no longer finite.',
    ),
    .maxStepsReached => throw SystemSolverException(
      'The $methodName did not converge within $maxSteps steps.',
    ),
  };
}

/// Runs an iterative method from [x0], like [iterativeSolution], but returns a
/// copy of the values after each step and doesn't throw when the method
/// doesn't converge.
({List<List<T>> steps, bool converged}) iterativeSteps<T>({
  required List<T> x0,
  required IterationStep<T> step,
  required double precision,
  required int maxSteps,
}) {
  final steps = <List<T>>[];
  final outcome = _iterate(
    x: List<T>.of(x0, growable: false),
    step: step,
    precision: precision,
    maxSteps: maxSteps,
    onStep: (x) => steps.add(List<T>.of(x, growable: false)),
  );

  return (steps: steps, converged: outcome == .converged);
}

/// Returns the step of the Jacobi method for the system `Ax = b`, where `A` is
/// [matrix] and `b` is [knownValues]. The new components are computed from the
/// previous ones only.
IterationStep<double> jacobiStep(RealMatrix matrix, List<double> knownValues) {
  final n = knownValues.length;
  final a = matrix.flattenData;
  final previous = List<double>.filled(n, 0);

  return (x) {
    previous.setAll(0, x);
    var maxChange = 0.0;
    var maxValue = 0.0;

    for (var i = 0; i < n; ++i) {
      final row = n * i;
      var sigma = 0.0;
      for (var j = 0; j < n; ++j) {
        if (j != i) {
          sigma += a[row + j] * previous[j];
        }
      }

      final updated = (knownValues[i] - sigma) / a[row + i];
      maxChange = math.max(maxChange, (updated - previous[i]).abs());
      maxValue = math.max(maxValue, updated.abs());
      x[i] = updated;
    }

    return (maxChange: maxChange, maxValue: maxValue);
  };
}

/// Returns the step of the Successive Over-Relaxation method with relaxation
/// factor [w] for the system `Ax = b`, where `A` is [matrix] and `b` is
/// [knownValues]. With `w = 1`, this is the step of the Gauss-Seidel method.
///
/// The components are updated in place, so each update uses the components
/// already computed in the same step.
IterationStep<double> sorStep(
  RealMatrix matrix,
  List<double> knownValues,
  double w,
) {
  final n = knownValues.length;
  final a = matrix.flattenData;

  return (x) {
    var maxChange = 0.0;
    var maxValue = 0.0;

    for (var i = 0; i < n; ++i) {
      final row = n * i;
      var sigma = 0.0;
      for (var j = 0; j < n; ++j) {
        if (j != i) {
          sigma += a[row + j] * x[j];
        }
      }

      final updated =
          (1 - w) * x[i] + w * (knownValues[i] - sigma) / a[row + i];
      maxChange = math.max(maxChange, (updated - x[i]).abs());
      maxValue = math.max(maxValue, updated.abs());
      x[i] = updated;
    }

    return (maxChange: maxChange, maxValue: maxValue);
  };
}

/// The complex version of [jacobiStep]. Sizes are compared with the modulus.
IterationStep<Complex> complexJacobiStep(
  ComplexMatrix matrix,
  List<Complex> knownValues,
) {
  final n = knownValues.length;
  final a = matrix.flattenData;
  final previous = List<Complex>.filled(n, const Complex.zero());

  return (x) {
    previous.setAll(0, x);
    var maxChange = 0.0;
    var maxValue = 0.0;

    for (var i = 0; i < n; ++i) {
      final row = n * i;
      var sigma = const Complex.zero();
      for (var j = 0; j < n; ++j) {
        if (j != i) {
          sigma += a[row + j] * previous[j];
        }
      }

      final updated = (knownValues[i] - sigma) / a[row + i];
      maxChange = math.max(maxChange, (updated - previous[i]).abs());
      maxValue = math.max(maxValue, updated.abs());
      x[i] = updated;
    }

    return (maxChange: maxChange, maxValue: maxValue);
  };
}

/// The complex version of [sorStep]. The relaxation factor [w] is real and
/// sizes are compared with the modulus.
IterationStep<Complex> complexSorStep(
  ComplexMatrix matrix,
  List<Complex> knownValues,
  double w,
) {
  final n = knownValues.length;
  final a = matrix.flattenData;
  final factor = Complex.fromReal(w);
  final complement = Complex.fromReal(1 - w);

  return (x) {
    var maxChange = 0.0;
    var maxValue = 0.0;

    for (var i = 0; i < n; ++i) {
      final row = n * i;
      var sigma = const Complex.zero();
      for (var j = 0; j < n; ++j) {
        if (j != i) {
          sigma += a[row + j] * x[j];
        }
      }

      final updated =
          complement * x[i] + factor * (knownValues[i] - sigma) / a[row + i];
      maxChange = math.max(maxChange, (updated - x[i]).abs());
      maxValue = math.max(maxValue, updated.abs());
      x[i] = updated;
    }

    return (maxChange: maxChange, maxValue: maxValue);
  };
}
