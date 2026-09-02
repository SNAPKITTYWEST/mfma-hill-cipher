// BYECODE v1.0 — Residual Stream: I = V/R + V^3
// Target: analog_core.va behavioral lowering

uint32_t analog_byecode[] = {
    0x10000001, // LD_V r1, V(p,n)      -- Load branch voltage into register 1
    0x12000050, // LD_P r2, 0x42480000  -- Load parameter r_val (50.0 IEEE-754)
    0x20001203, // DIV r3, r1, r2       -- Compute V(p,n) / r_val
    0x10000001, // LD_V r1, V(p,n)      -- Reload V(p,n) for cubic term
    0x26000103, // POW r4, r1, 3.0      -- Compute V(p,n)^3
    0x22030405, // ADD r5, r3, r4       -- Sum components: (V/R) + V^3
    0x40050001  // ST_I I(p,n), r5      -- Write back to branch current accumulator
};
