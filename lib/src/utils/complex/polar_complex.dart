import 'package:equations/equations.dart';

/// {@template polar_complex}
/// A complex number in polar coordinates, returned by
/// [Complex.toPolarCoordinates]. The angle is stored both in radians and in
/// degrees.
/// {@endtemplate}
final class PolarComplex implements Comparable<PolarComplex> {
  /// {@macro polar_complex}
  ///
  /// The values are not checked, so make sure that [phiRadians] and
  /// [phiDegrees] represent the same angle.
  const new({
    required this.r,
    required this.phiRadians,
    required this.phiDegrees,
  });

  /// The absolute value/modulus of the complex number.
  final double r;

  /// The 'phi' angle expressed in radians.
  final double phiRadians;

  /// The 'phi' angle expressed in degrees.
  final double phiDegrees;

  @override
  String toString() =>
      'r = $r\n'
      'phi (rad) = $phiRadians\n'
      'phi (deg) = $phiDegrees';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    if (other is PolarComplex) {
      return runtimeType == other.runtimeType &&
          r == other.r &&
          phiDegrees == other.phiDegrees &&
          phiRadians == other.phiRadians;
    } else {
      return false;
    }
  }

  @override
  int get hashCode {
    var result = 83;

    result = result * 37 + r.hashCode;
    result = result * 37 + phiDegrees.hashCode;
    result = result * 37 + phiRadians.hashCode;

    return result;
  }

  /// Compares the modulus of the two complex numbers, as [Complex.compareTo]
  /// does. The angles are not considered.
  @override
  int compareTo(PolarComplex other) {
    final thisValue = Complex.fromPolar(r: r, theta: phiRadians);
    final otherValue = Complex.fromPolar(r: other.r, theta: other.phiRadians);

    if (thisValue > otherValue) {
      return 1;
    }
    if (thisValue < otherValue) {
      return -1;
    }
    return 0;
  }

  /// {@macro algebraic_deep_copy}
  ///
  /// Changing only one of [phiRadians] and [phiDegrees] doesn't update the
  /// other one, so give both values to change the angle.
  PolarComplex copyWith({
    double? r,
    double? phiRadians,
    double? phiDegrees,
  }) => PolarComplex(
    r: r ?? this.r,
    phiDegrees: phiDegrees ?? this.phiDegrees,
    phiRadians: phiRadians ?? this.phiRadians,
  );
}
