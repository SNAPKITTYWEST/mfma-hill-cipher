BYECODE v1.0 — Artix-7 ISA Specification

Target: AMD/Xilinx Artix-7 (XC7A35T / XC7A100T)

=== INSTRUCTION FORMAT ===
Fixed 32-bit width. RISC-style single-cycle execution.

  [31:24]  Opcode      (8 bits) — Primary operation selector
  [23:20]  Rd          (4 bits) — Destination register (r0-r15)
  [19:16]  Ra          (4 bits) — Source register 1
  [15:12]  Rb/Mode     (4 bits) — Source register 2 or immediate flag
  [11:0]   Imm/Offset  (12 bits)— Immediate, branch ID, or sparse matrix coordinate

=== REGISTER FILE ===
16 x FP32 registers: r0..r15
r0 is hardwired to float 0.0

=== OPCODE RANGES ===
  0x10-0x19  Analog branch loads (LD_V, LD_V_PREV)
  0x20-0x29  Arithmetic (DIV, ADD, MUL, POW)
  0x50-0x5F  Temporal differential (LD_DT, SUB)
  0x70-0x7F  Sparse Jacobian emission (SQR, EMIT_JAC, CHECK_CONV)

=== FULL OPCODE TABLE ===
| Opcode | Mnemonic | Operands | Description |
|--------|----------|----------|-------------|
| 0x10 | LD_V | Rd, Branch | Load branch voltage into Rd |
| 0x12 | LD_P | Rd, Imm32 | Load immediate FP32 constant into Rd |
| 0x20 | DIV | Rd, Ra, Rb | FP division (Ra / Rb) |
| 0x22 | ADD | Rd, Ra, Rb | FP addition (Ra + Rb) |
| 0x24 | MUL | Rd, Ra, Rb | FP multiplication (Ra * Rb) |
| 0x26 | POW | Rd, Ra, Exp | FP exponentiation (Ra ^ Exp) |
| 0x40 | ST_I | Branch, Rs | Commit to residual matrix vector |
| 0x50 | LD_V_PREV | Rd, Branch | Load voltage at t_n |
| 0x52 | LD_DT | Rd, Imm32 | Load timestep dt |
| 0x60 | SUB | Rd, Ra, Rb | FP subtraction (Ra - Rb) |
| 0x70 | SQR | Rd, Ra | FP square (Ra * Ra) |
| 0x72 | MUL_IMM | Rd, Ra, Imm32 | Multiply register by immediate |
| 0x74 | EMIT_JAC | Row, Col, Rs | Commit to sparse Jacobian (i,j) |
| 0x76 | ADD_ACC | Rd, Ra, Rb | Accumulate into Jacobian diagonal |
| 0x78 | CHECK_CONV | Tol, Status | L_inf norm convergence check |

=== RESOURCE MAPPING (Artix-7 XC7A100T) ===
| Primitive | Xilinx Block | BYECODE Function |
|-----------|--------------|------------------|
| DSP48E1 | Slices | 3V^2, C/dt scaling, multiply-accumulate |
| RAMB36E1 | Block RAM | Instruction memory (8Kx32), state vectors |
| MMCME2_BASE | Clock Mgr | 100 MHz low-jitter clock domain |
| LUT6/FF | SLICE | 16-register file, PC, decode FSM |

=== SYNTHESIS RESULTS (Estimated) ===
  LUTs:     <450
  FFs:      <320
  DSP48E1:  1
  RAMB36E1: 1 (instruction memory)
  Fmax:     100 MHz
  Fabric remaining: >90% (for parallel analog channels)
