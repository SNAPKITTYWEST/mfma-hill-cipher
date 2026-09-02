// BYECODE v1.0 — Newton-Raphson Jacobian Assembly
// Combined Residual + Jacobian for:
//   F(V) = V/R + V^3 + C/dt*(V(t_{n+1}) - V(t_n))
//   J(V) = 1/R + 3*V^2 + C/dt
// R = 50.0, C = 1.0, dt = 1.0us

uint32_t jacobian_byecode[] = {
    // Pass A: Residual F(V)
    0x10000001, // LD_V r1, V(p,n)           -- Load V(t_{n+1})
    0x70010102, // SQR r2, r1                -- r2 = V^2
    0x24020102, // MUL r2, r1, r1            -- r2 = V^2 (redundant, cleaner)

    // Non-linear derivative: 3*V^2
    0x12044040, // LD_P r4, 0x40400000       -- Load 3.0
    0x24050204, // MUL r5, r2, r4            -- r5 = 3 * V^2

    // Linear conduction: 1/R = 0.02
    0x12063CA3, // LD_P r6, 0x3CA3D70A       -- Load 1/50.0

    // Dynamic capacitance: C/dt = 1e6
    0x12074974, // LD_P r7, 0x49742400       -- Load 1.0/1.0e-6

    // Accumulate Jacobian diagonal: J_pp = 1/R + 3V^2 + C/dt
    0x22080605, // ADD r8, r6, r5            -- r8 = 1/R + 3V^2
    0x22090807, // ADD r9, r8, r7            -- r9 = J_pp (total diagonal)

    // Emit to sparse matrix (CSR/CSC format)
    0x74010109  // EMIT_JAC row=1 col=1 rs=r9
};
