import 'package:equations/equations.dart';

/// {@template algebraic_inequality_type}
/// The kind of [Algebraic] inequality to solve.
/// {@endtemplate}
enum AlgebraicInequalityType {
  /// An inequality of the form _P(x) < 0_.
  lessThan,

  /// An inequality of the form _P(x) <= 0_.
  lessThanOrEqualTo,

  /// An inequality of the form _P(x) > 0_.
  greaterThan,

  /// An inequality of the form _P(x) >= 0_.
  greaterThanOrEqualTo,
}

/// {@template algebraic_inequality_solution}
/// A solution of an [Algebraic] inequality.
/// {@endtemplate}
sealed class AlgebraicInequalitySolution {
  /// {@macro algebraic_inequality_solution}
  const new({
    required this.isInclusive,
  });

  /// Whether the boundaries are part of the solution.
  final bool isInclusive;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is AlgebraicInequalitySolution) {
      return runtimeType == other.runtimeType &&
          isInclusive == other.isInclusive;
    }

    return false;
  }

  @override
  int get hashCode => isInclusive.hashCode;
}

/// {@template algebraic_inequality_interval}
/// A solution of an [Algebraic] inequality that is the interval between
/// [start] and [end]. The two values are equal when the solution is a single
/// point.
/// {@endtemplate}
class AlgebraicInequalityInterval extends AlgebraicInequalitySolution {
  /// {@macro algebraic_inequality_interval}
  const new({
    required this.start,
    required this.end,
    required super.isInclusive,
  });

  /// The start of the interval.
  final double start;

  /// The end of the interval.
  final double end;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is AlgebraicInequalityInterval) {
      return runtimeType == other.runtimeType &&
          start == other.start &&
          end == other.end &&
          isInclusive == other.isInclusive;
    }

    return false;
  }

  @override
  int get hashCode => Object.hash(
    start,
    end,
    isInclusive,
  );

  @override
  String toString() =>
      'Interval(start: $start, end: $end, isInclusive: $isInclusive)';
}

/// {@template algebraic_inequality_smaller_than}
/// A solution of an [Algebraic] inequality made of the real numbers smaller
/// than [value].
/// {@endtemplate}
class AlgebraicInequalitySmallerThan extends AlgebraicInequalitySolution {
  /// {@macro algebraic_inequality_smaller_than}
  const new({
    required this.value,
    required super.isInclusive,
  });

  /// The upper bound of the solution.
  final double value;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is AlgebraicInequalitySmallerThan) {
      return runtimeType == other.runtimeType &&
          value == other.value &&
          isInclusive == other.isInclusive;
    }

    return false;
  }

  @override
  int get hashCode => Object.hash(
    value,
    isInclusive,
  );

  @override
  String toString() => 'SmallerThan(value: $value, isInclusive: $isInclusive)';
}

/// {@template algebraic_inequality_greater_than}
/// A solution of an [Algebraic] inequality made of the real numbers greater
/// than [value].
/// {@endtemplate}
class AlgebraicInequalityGreaterThan extends AlgebraicInequalitySolution {
  /// {@macro algebraic_inequality_greater_than}
  const new({
    required this.value,
    required super.isInclusive,
  });

  /// The lower bound of the solution.
  final double value;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is AlgebraicInequalityGreaterThan) {
      return runtimeType == other.runtimeType &&
          value == other.value &&
          isInclusive == other.isInclusive;
    }

    return false;
  }

  @override
  int get hashCode => Object.hash(
    value,
    isInclusive,
  );

  @override
  String toString() => 'GreaterThan(value: $value, isInclusive: $isInclusive)';
}

/// {@template algebraic_inequality_all_real_numbers}
/// A solution of an [Algebraic] inequality that includes all real numbers.
/// {@endtemplate}
class AlgebraicInequalityAllRealNumbers extends AlgebraicInequalitySolution {
  /// {@macro algebraic_inequality_all_real_numbers}
  const new() : super(isInclusive: true);

  @override
  String toString() => 'AllRealNumbers(isInclusive: $isInclusive)';
}
