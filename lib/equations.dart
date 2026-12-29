/// The `equations` package helps you with:
///
///  - solving polynomial equations and inequalities;
///  - solving nonlinear equations;
///  - solving systems of nonlinear equations;
///  - solving ordinary differential equations and systems of them, both
///    initial value problems and boundary value problems;
///  - solving systems of linear equations, with real or complex coefficients.
///
/// In addition, you can also find utilities to work with:
///
///  - real and complex matrices;
///  - complex numbers;
///  - integral evaluation;
///  - data interpolation.
library;

export 'package:fraction/fraction.dart';

export 'src/algebraic/algebraic.dart';
export 'src/algebraic/utils/algebraic_inequality.dart';
export 'src/algebraic/utils/algebraic_inequality_solver.dart';
export 'src/algebraic/utils/polynomial_long_division.dart';
export 'src/algebraic/utils/sylvester_matrix.dart';
export 'src/integral/numerical_integration.dart';
export 'src/integral/types/adaptive_quadrature.dart';
export 'src/integral/types/intervals_integration.dart';
export 'src/integral/types/intervals_methods/boole_rule.dart';
export 'src/integral/types/intervals_methods/gauss_legendre_rule.dart';
export 'src/integral/types/intervals_methods/midpoint_rule.dart';
export 'src/integral/types/intervals_methods/simpson_rule.dart';
export 'src/integral/types/intervals_methods/trapezoidal_rule.dart';
export 'src/interpolation/interpolation.dart';
export 'src/interpolation/types/linear_interpolation.dart';
export 'src/interpolation/types/newton_interpolation.dart';
export 'src/interpolation/types/polynomial_interpolation.dart';
export 'src/interpolation/types/spline_interpolation.dart';
export 'src/interpolation/utils/interpolation_node.dart';
export 'src/nonlinear/nonlinear.dart';
export 'src/nonlinear/types/bisection.dart';
export 'src/nonlinear/types/brent.dart';
export 'src/nonlinear/types/chords.dart';
export 'src/nonlinear/types/newton.dart';
export 'src/nonlinear/types/regula_falsi.dart';
export 'src/nonlinear/types/ridders.dart';
export 'src/nonlinear/types/secant.dart';
export 'src/nonlinear/types/steffensen.dart';
export 'src/nonlinear_system/nonlinear_system.dart';
export 'src/nonlinear_system/types/broyden.dart';
export 'src/nonlinear_system/types/levenberg_marquardt.dart';
export 'src/nonlinear_system/types/newton_system.dart';
export 'src/ode/bvp/bvp_solver.dart';
export 'src/ode/bvp/types/shooting_method.dart';
export 'src/ode/ode_solution.dart' show OdeSolution;
export 'src/ode/ode_solver.dart';
export 'src/ode/types/adaptive_methods/bogacki_shampine.dart';
export 'src/ode/types/adaptive_methods/dormand_prince.dart';
export 'src/ode/types/adaptive_methods/rosenbrock23.dart';
export 'src/ode/types/adaptive_methods/runge_kutta_fehlberg.dart';
export 'src/ode/types/adaptive_ode_solver.dart';
export 'src/ode/types/fixed_step_methods/backward_euler.dart';
export 'src/ode/types/fixed_step_methods/explicit_euler.dart';
export 'src/ode/types/fixed_step_methods/heun.dart';
export 'src/ode/types/fixed_step_methods/midpoint_method.dart';
export 'src/ode/types/fixed_step_methods/runge_kutta4.dart';
export 'src/ode/types/fixed_step_ode_solver.dart';
export 'src/system/complex_system.dart';
export 'src/system/system.dart';
export 'src/system/types/complex/complex_cholesky.dart';
export 'src/system/types/complex/complex_gauss.dart';
export 'src/system/types/complex/complex_gauss_seidel.dart';
export 'src/system/types/complex/complex_jacobi.dart';
export 'src/system/types/complex/complex_lu.dart';
export 'src/system/types/complex/complex_sor.dart';
export 'src/system/types/real/cholesky.dart';
export 'src/system/types/real/gauss.dart';
export 'src/system/types/real/gauss_seidel.dart';
export 'src/system/types/real/jacobi.dart';
export 'src/system/types/real/lu.dart';
export 'src/system/types/real/sor.dart';
export 'src/system/utils/matrix.dart';
export 'src/system/utils/matrix/complex_matrix.dart';
export 'src/system/utils/matrix/real_matrix.dart';
export 'src/utils/complex/complex.dart';
export 'src/utils/complex/polar_complex.dart';
export 'src/utils/exceptions/exceptions.dart';
export 'src/utils/exceptions/types/algebraic_exception.dart';
export 'src/utils/exceptions/types/complex_exception.dart';
export 'src/utils/exceptions/types/interpolation_exception.dart';
export 'src/utils/exceptions/types/matrix_exception.dart';
export 'src/utils/exceptions/types/nonlinear_exception.dart';
export 'src/utils/exceptions/types/nonlinear_system_exception.dart';
export 'src/utils/exceptions/types/numerical_integration_exception.dart';
export 'src/utils/exceptions/types/ode_exception.dart';
export 'src/utils/exceptions/types/parser_exception.dart';
export 'src/utils/exceptions/types/poly_long_division_exception.dart';
export 'src/utils/exceptions/types/system_solver_exception.dart';
export 'src/utils/expression_parser.dart';
export 'src/utils/factorial.dart';
export 'src/utils/multi_expression_parser.dart';
