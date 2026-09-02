Analytical Jacobian Formulation
================================

For the non-linear memristive branch and backward-Euler capacitor:

Residual F(V_{n+1}):
  F(V) = V/R + V^3 + C/dt * (V(t_{n+1}) - V(t_n))

Jacobian J = dF/dV:
  J(V) = 1/R + 3*V^2 + C/dt

Parameters:
  R = 50.0  (memristive resistance)
  C = 1.0   (capacitance)
  dt = 1.0e-6  (timestep)

Diagonal Dominance:
  As dt -> 0, C/dt -> infinity, guaranteeing strict diagonal
  dominance in the sparse system matrix J*dV = -F.

Convergence:
  Newton-Raphson achieves quadratic convergence rate when
  the Jacobian is exact (not approximated).
