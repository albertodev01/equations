import 'package:equations/equations.dart';
import 'package:equations/src/interpolation/utils/spline_function.dart';

/// {@template spline_interpolation}
/// Performs spline interpolation given a set of control points. A **spline** is
/// a function defined piecewise by polynomials. The type of spline depends on
/// the `y` values of the nodes:
///
///  - if they are monotonic (either non-decreasing or non-increasing), a
///    monotone cubic spline is used, so the interpolated values are monotonic
///    as well;
///  - otherwise, a linear spline is used, which joins the nodes with straight
///    lines.
///
/// Values of `x` outside of the nodes' range are not extrapolated: the `y`
/// value of the closest node is returned.
///
/// At least 2 nodes are required and their `x` values must be strictly
/// increasing, otherwise [compute] throws an [InterpolationException].
/// {@endtemplate}
base class SplineInterpolation extends Interpolation {
  /// {@macro spline_interpolation}
  const new({
    required super.nodes,
  });

  @override
  double compute(double x) =>
      SplineFunction.generate(nodes: nodes).interpolate(x);
}
