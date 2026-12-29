import 'package:equations/equations.dart';

/// {@template intervals_integration}
/// This class is extended by classes whose algorithms divide the integration
/// interval into smaller subintervals to compute the result. There are
/// currently five subclasses of [IntervalsIntegration]:
///
///  - [TrapezoidalRule]
///  - [SimpsonRule]
///  - [MidpointRule]
///  - [BooleRule]
///  - [GaussLegendreRule]
///
/// For a different approach that doesn't use [intervals], see
/// [AdaptiveQuadrature].
///
/// ## Details
///
/// Interval-based methods (like the subclasses of this class) use a fixed
/// number of equally sized subintervals to approximate the integral. The
/// accuracy depends on the number of intervals specified by the user.
///
/// In contrast, adaptive quadrature methods (see [AdaptiveQuadrature])
/// automatically adjust the subinterval sizes based on the function's behavior,
/// using more subdivisions where the function varies rapidly and fewer where it
/// is smooth.
///
/// Interval-based methods don't check the values of the function. If it isn't
/// finite at one of the sampled points, the result isn't finite either and no
/// exception is thrown.
/// {@endtemplate}
abstract base class IntervalsIntegration extends NumericalIntegration {
  /// {@macro intervals_integration}
  const new({
    required super.function,
    required super.lowerBound,
    required super.upperBound,
    required this.intervals,
  });

  /// The number of subintervals into which the algorithm splits the interval
  /// `[lowerBound, upperBound]`.
  final int intervals;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is IntervalsIntegration) {
      return runtimeType == other.runtimeType &&
          function == other.function &&
          lowerBound == other.lowerBound &&
          upperBound == other.upperBound &&
          intervals == other.intervals;
    } else {
      return false;
    }
  }

  @override
  int get hashCode => Object.hash(
    function,
    lowerBound,
    upperBound,
    intervals,
  );

  @override
  String toString() {
    final lower = lowerBound.toStringAsFixed(2);
    final upper = upperBound.toStringAsFixed(2);

    return '$function on [$lower, $upper]\nUsing $intervals intervals';
  }
}
