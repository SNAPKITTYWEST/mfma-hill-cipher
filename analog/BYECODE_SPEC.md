BYECODE v1.0 — Analog Runtime Binary Specification
Target: Local-first, low-latency analog differential equation solvers
Mixed-signal execution runtime bytecode format

=== OPCODE MAP ===

| Opcode | Mnemonic | Operands | Description |
|--------|----------|----------|-------------|
| 0x10 | LD_V | Rd, Branch | Load branch voltage into register Rd |
| 0x12 | LD_P | Rd, Imm32 | Load immediate parameter (FP32) into Rd |
| 0x20 | DIV | Rd, Ra, Rb | FP division (Ra / Rb) |
| 0x22 | ADD | Rd, Ra, Rb | FP addition (Ra + Rb) |
| 0x24 | MUL | Rd, Ra, Rb | FP multiplication (Ra * Rb) |
| 0x26 | POW | Rd, Ra, Exp | FP exponentiation (Ra ^ Exp) |
| 0x40 | ST_I | Branch, Rs | Commit to residual matrix vector |
| 0x50 | LD_V_PREV | Rd, Branch | Load voltage at previous timestep t_n |
| 0x52 | LD_DT | Rd, Imm32 | Load timestep delta_t (FP32) |
| 0x60 | SUB | Rd, Ra, Rb | FP subtraction (Ra - Rb) |
| 0x70 | SQR | Rd, Ra | FP square (Ra * Ra) |
| 0x72 | MUL_IMM | Rd, Ra, Imm32 | Multiply register by immediate constant |
| 0x74 | EMIT_JAC | RowIdx, ColIdx, Rs | Commit partial derivative to sparse matrix (i,j) |
| 0x76 | ADD_ACC | Rd, Ra, Rb | Accumulate into Jacobian diagonal/off-diagonal |
| 0x78 | CHECK_CONV | Tolerance, Status | L_inf norm check against convergence threshold |

=== REGISTER FILE ===
32 x FP32 registers: r0..r31

=== ENCODING ===
All instructions are 32 bits packed:
  [31:24] = opcode (8 bits)
  [23:20] = Rd (4 bits)
  [19:16] = Ra (4 bits)
  [15:12] = Rb (4 bits)
  [11:0]  = Imm/Addr (12 bits)
