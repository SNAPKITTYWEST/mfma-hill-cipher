// BYECODE v1.0 — Backward-Euler DDT Lowering
// I_C(t_{n+1}) = C/dt * (V(t_{n+1}) - V(t_n))
// Assuming C = 1.0F, dt provided by runtime

uint32_t ddt_byecode[] = {
    0x10000001, // LD_V r1, V(p,n)      -- Load V(t_{n+1})
    0x50000001, // LD_V_PREV r1, V(p,n) -- Load V(t_n)
    0x60001203, // SUB r3, r1, r2       -- Delta_V = V(t_{n+1}) - V(t_n)
    0x52000004, // LD_DT r4, 0x3F800000 -- Load dt (example: 1.0us)
    0x20003405, // DIV r5, r3, r4       -- V_diff / dt
    0x12000006, // LD_P r6, 0x3F800000  -- C = 1.0
    0x24005607, // MUL r7, r5, r6       -- Scale by capacitance
    0x40070001  // ST_I I(p,n), r7      -- Commit to current accumulator
};
