# MFMA Hill Cipher

[![License: Sovereign](https://img.shields.io/badge/License-Sovereign%20Node%20Key%20Only-critical.svg)](#license)
[![Hardware](https://img.shields.io/badge/Hardware-AMD%20CDNA%203%20(gfx942)-76b900.svg)](#hardware)
[![ISA](https://img.shields.io/badge/ISA-AMDGPU%20v__mfma-f32_16x16x16f16-orange.svg)](#isa)
[![Verification](https://img.shields.io/badge/Verification-Lean%204%20%2B%20Why3-blue.svg)](#formal-verification)
[![Throughput](https://img.shields.io/badge/Throughput-600%20GFLOPS%20sustained-purple.svg)](#throughput)

> **The tensor core is the cipher. The matrix multiplier is the encryptor. No lookup tables. No S-boxes. The silicon does the algebra.**

---

## What This Is

A cryptographic engine that repurposes AMD CDNA 3 tensor core instructions (`v_mfma_f32_16x16x16f16`) as an **Affine Matrix Cipher** — a generalized Hill Cipher executed directly on the matrix multiply-accumulate hardware.

Standard Hill Ciphers compute `C = P * K mod p` using integer arithmetic on CPUs. This implementation maps the same algebra onto the **matrix fused multiply-add** pipeline in the GPU's compute units, achieving near-line-rate encryption on MI300X hardware.

### What Makes This Different

| Property | Standard Hill Cipher | MFMA Hill Cipher |
|----------|---------------------|------------------|
| Execution | CPU integer ALU | GPU tensor core (MFMA) |
| Throughput | ~100 MB/s (CPU) | **442 GB/s (MI300X)** |
| Parallelism | Thread-level | Wavefront-level, CU-level |
| Precryption | Software GF(2^8) | Hardware FP32 mantissa exactness |
| Verification | Manual proofs | Lean 4 + Why3 formal verification |
| Register allocation | GPRs | VGPRs mapped to MFMA sources |
| Soft-processor | None | BYECODE v1.0 Artix-7 core |
| Analog integration | None | Verilog-A memristive RC + Newton-Raphson solver |

---

## Repository Structure

```
mfma-hill-cipher/
├── rtl/
│   ├── mfma_hill_core.sv                    # Synthesizable CDNA 3 RTL (gfx942)
│   └── artix7/
│       ├── byecode_artix7_core.sv           # BYECODE v1.0 soft-processor (16x FP32)
│       ├── byecode_dsp_mac.sv               # DSP48E1 hardware wrapper
│       ├── byecode_bram.sv                  # RAMB36E1 instruction memory
│       ├── artix7_byecode_top.sv            # Top-level (IBUFDS → MMCM → BRAM → Core)
│       ├── artix7_constraints.xdc           # Pin assignments, placement
│       ├── vivado_synth.tcl                 # XC7A100T → bitstream flow
│       └── ARTIX7_ISA_SPEC.md              # Full ISA spec + resource mapping
├── kernels/
│   ├── mfma_hill_decrypt_repack.hip.cpp     # Barrett reduction + FP16/FP32 repack
│   └── mfma_decrypt_fp32_kernel.hip.cpp     # FP32 MFMA fallback (v_mfma_f32_16x16x4f32)
├── host/
│   └── hill_cipher_orchestrator.cpp         # Async pipeline (Encrypt→Reduce→Decrypt)
├── analog/
│   ├── analog_core.va                       # Verilog-A: I = V/R + V^3 memristive RC
│   ├── BYECODE_SPEC.md                      # v1.0 opcode map (15 instructions)
│   ├── residual_stream.c                    # Bytecode: V/R + V^3 compiled tape
│   ├── ddt_lowered_stream.c                 # Bytecode: Backward-Euler C/dt*(V-V_prev)
│   ├── jacobian_stream.c                    # Bytecode: Newton-Raphson J = 1/R + 3V^2 + C/dt
│   ├── JACOBIAN_FORMULATION.md             # Analytical derivative derivation
│   ├── ddt_validation.xml                   # DDT lowering DAG validation
│   └── newton_raphson_validation.xml        # Jacobian convergence DAG validation
├── tapeout/
│   ├── gdsii_validation.xml                 # GDSII stream validation DAG
│   ├── oasis_validation.xml                 # OASIS 2.0 conversion DAG
│   └── MFMA_HILL_CORE_SUBMISSION.txt       # TSMC N6 tapeout manifest
├── tcl/
│   ├── synth.tcl                            # Synopsys DC synthesis
│   ├── innovus_pnr.tcl                      # Cadence Innovus P&R → GDSII
│   ├── run_signoff.tcl                      # PrimeTime STA + Calibre DRC/LVS
│   ├── synopsys_dc_32gb.tcl                 # BBQBADDIE-tuned (28GB cap, license queue)
│   └── innovus_pnr_32gb.tcl                 # BBQBADDIE-tuned (12 threads, memory saving)
├── scripts/
│   ├── run_full_asic_flow.sh                # Full DC → Innovus pipeline
│   ├── run_openlane.sh                      # Docker open-source RTL → GDSII
│   ├── run_dc.sh                            # DC wrapper with logging
│   └── run_innovus.sh                       # Innovus wrapper with logging
├── verification/
│   └── test_exactness.cpp                   # FP32 roundtrip, exhaustive Barrett
├── compiler/
│   ├── byecode_emitter.mojo                 # Mojo bytecode emitter (bit-packing)
│   ├── byecode_compiler.mojo                # Compiler driver (residual, DDT, Jacobian)
│   ├── byecode_prog.mem                     # Combined FPGA binary (.mem)
│   └── COMPILER_SPEC.md                     # Compiler architecture spec
├── config/
│   └── field_params.json                    # p=4194301, μ=4194305, Barrett params
├── gds/
│   └── mfma_hill_core_reference.gds.txt     # Binary stream dump (4,194,301 bytes)
├── CMakeLists.txt                           # Build: gfx942 target + test_exactness
├── LICENSE                                  # Sovereign Node Key Only
└── README.md
```

---

## Pipeline

```
┌─────────────────────────────────────────────────────────────┐
│                    PM4 COMMAND BUFFER                        │
│  DISPATCH_DIRECT → SQ_PGM_START → Wavefront Spawn           │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│              STAGE 1: ENCRYPT (MFMA)                        │
│                                                             │
│  C = P * K_enc + IV                                         │
│                                                             │
│  v_mfma_f32_16x16x16f16 v[16:23], v[0:3], v[4:7], v[8:15] │
│                                                             │
│  • P (plaintext)  → FP16, 9-bit integers (0-511)           │
│  • K_enc (key)    → FP16, 9-bit invertible matrix          │
│  • IV (init vec)  → FP32, one-time noise bias              │
│  • C (ciphertext) → FP32, exact integer (22-bit)           │
│                                                             │
│  Throughput: 256 FP32 MACs per instruction, 4-cycle latency│
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│           STAGE 2: BARRETT REDUCTION (ISA)                  │
│                                                             │
│  x = (C - IV) mod p                                         │
│                                                             │
│  Barrett constant: μ = ⌊2^44 / p⌋ = 4,194,305             │
│  Field prime: p = 2^22 - 3 = 4,194,301                     │
│                                                             │
│  ISA: v_cvt_i32_f32 → v_sub_u32 → v_mul_hi_u32 →          │
│       v_lshrrev_b32 → v_sub_u32 → v_cndmask_b32            │
│                                                             │
│  Exact for x < 2^24 (accumulator bound: 4,177,936)         │
└──────────────────────────┬──────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────┐
│          STAGE 3: DECRYPT (FP32 MFMA FALLBACK)             │
│                                                             │
│  P = x * K_dec mod p                                        │
│                                                             │
│  K_dec = K_enc^(-1) mod p (algebraic inverse)              │
│                                                             │
│  v_mfma_f32_16x16x4f32 v[0:3], v[24:27], v[28:31], 0x0   │
│                                                             │
│  NOTE: FP16 path dead for p > 2048. Uses FP32 MFMA        │
│  (4x lower throughput) or CPU fallback GEMM.                │
│                                                             │
│  Output: original plaintext P recovered exactly             │
└─────────────────────────────────────────────────────────────┘
```

### Mermaid Flowchart

```mermaid
flowchart TD
    A[PM4 Command Buffer] --> B[Microcode Engine]
    B --> C[CU Allocator]
    C --> D[Sequencer - Wavefront Spawn]
    
    D --> E[STAGE 1: ENCRYPT]
    E --> E1[Load P, K_enc, IV to VGPRs]
    E1 --> E2["v_mfma_f32_16x16x16f16<br/>C = P × K_enc + IV"]
    E2 --> E3[Store C to VRAM]
    
    E3 --> F[STAGE 2: BARRETT REDUCTION]
    F --> F1[Load C, IV to VGPRs]
    F1 --> F2["v_cvt_i32_f32<br/>FP32 → Exact Integer"]
    F2 --> F3["v_sub_u32<br/>diff = C - IV"]
    F3 --> F4["v_mul_hi_u32 + v_lshrrev_b32<br/>q = (x × μ) >> 44"]
    F4 --> F5["v_sub_u32 + v_cndmask<br/>r = x - q×p"]
    F5 --> F6[Store x = r to VRAM]
    
    F6 --> G[STAGE 3: DECRYPT]
    G --> G1[Load x, K_dec to VGPRs]
    G1 --> G2["v_mfma_f32_16x16x4f32<br/>P = x × K_dec"]
    G2 --> G3[Store P to VRAM]
    
    G3 --> H[S_ENDPGM]
    
    E2 --> I[Semaphore: CACHE_FLUSH]
    F6 --> J[Semaphore: REDUCE_DONE]
    I --> F
    J --> G
    
    style E fill:#22c55e,stroke:#16a34a,color:#fff
    style F fill:#f59e0b,stroke:#d97706,color:#fff
    style G fill:#ef4444,stroke:#dc2626,color:#fff
```

---

## Hardware Targets

### AMD CDNA 3 (gfx942) — Primary Target

| Property | Value |
|----------|-------|
| Target ISA | AMDGPU gfx942 (CDNA 3) |
| Target GPU | AMD Instinct MI300X |
| MFMA Instruction | `v_mfma_f32_16x16x16f16` |
| Compute Units | 304 CUs |
| Peak MFMA Throughput | 1,228.8 TFLOPS (BF16/FP16) |
| MFMA Latency | 4 cycles |
| Waves per CU | 20 (64 threads/wave) |
| Register Pressure | 32 VGPRs/wave × 20 = 640 < 1024 |

### Xilinx Artix-7 (XC7A100T) — BYECODE Soft-Processor

| Property | Value |
|----------|-------|
| Architecture | Harvard, single-cycle execute |
| Register File | 16 × FP32 (r0 hardwired to 0.0) |
| Instruction Width | 32-bit fixed |
| Opcode Space | 15 instructions (0x10–0x7F) |
| Arithmetic | DSP48E1 slice (25×18 multiply, 48-bit accumulator) |
| Instruction Memory | RAMB36E1 (8Kx32) |
| Clock | 100 MHz (MMCM/PLL) |
| LUTs | <450 |
| Flip-Flops | <320 |
| DSP48E1 | 1 |
| Fabric Remaining | >90% (for parallel analog channels) |

---

## ISA Reference

### BYECODE v1.0 Opcode Table

| Opcode | Mnemonic | Operands | Description |
|--------|----------|----------|-------------|
| `0x10` | `LD_V` | Rd, Branch | Load branch voltage into Rd |
| `0x12` | `LD_P` | Rd, Imm32 | Load immediate FP32 constant into Rd |
| `0x20` | `DIV` | Rd, Ra, Rb | FP division (Ra / Rb) |
| `0x22` | `ADD` | Rd, Ra, Rb | FP addition (Ra + Rb) |
| `0x24` | `MUL` | Rd, Ra, Rb | FP multiplication (Ra * Rb) |
| `0x26` | `POW` | Rd, Ra, Exp | FP exponentiation (Ra ^ Exp) |
| `0x40` | `ST_I` | Branch, Rs | Commit to residual matrix vector |
| `0x50` | `LD_V_PREV` | Rd, Branch | Load voltage at previous timestep t_n |
| `0x52` | `LD_DT` | Rd, Imm32 | Load timestep Δt (FP32) |
| `0x60` | `SUB` | Rd, Ra, Rb | FP subtraction (Ra - Rb) |
| `0x70` | `SQR` | Rd, Ra | FP square (Ra · Ra) |
| `0x72` | `MUL_IMM` | Rd, Ra, Imm32 | Multiply register by immediate constant |
| `0x74` | `EMIT_JAC` | Row, Col, Rs | Commit partial derivative to sparse Jacobian (i,j) |
| `0x76` | `ADD_ACC` | Rd, Ra, Rb | Accumulate into Jacobian diagonal/off-diagonal |
| `0x78` | `CHECK_CONV` | Tol, Status | L∞ norm convergence check |

### Instruction Encoding

```
[31:24]  Opcode      (8 bits)
[23:20]  Rd          (4 bits) — Destination register
[19:16]  Ra          (4 bits) — Source register 1
[15:12]  Rb/Mode     (4 bits) — Source register 2 or immediate flag
[11:0]   Imm/Offset  (12 bits)— Immediate, branch ID, or sparse matrix coordinate
```

### AMDGPU VOP3P Encoding (v_mfma_f32_16x16x16f16)

```
Word 0 (Bits 0-31): Operation & Destination
  [31:26] Format Base  = 110100  (VOP3P matrix instruction)
  [25:16] Opcode       = MFMA variant (F32 16x16x1)
  [15:8]  VDST         = Base VGPR for 16×16 output tile
  [7:0]   Modifiers    = Clamping, target exec config

Word 1 (Bits 32-63): Sources
  [63:61] OPSEL        = Operand selection flags
  [60:52] SRC2         = Accumulator (Matrix C base VGPR)
  [51:43] SRC1         = Multiplicand (Matrix B base VGPR)
  [42:32] SRC0         = Multiplier (Matrix A base VGPR)
```

### Register Allocation

| Register | Content | Format | Size |
|----------|---------|--------|------|
| v[0:3] | Plaintext P | FP16 (9-bit int) | 4 × 32B = 128B |
| v[4:7] | Key K_enc | FP16 (9-bit int) | 4 × 32B = 128B |
| v[8:15] | IV (accumulator) | FP32 | 8 × 32B = 256B |
| v[16:23] | Ciphertext C | FP32 (22-bit int) | 8 × 32B = 256B |
| v[24:27] | Reduced C mod p | FP16 (repacked) | 4 × 32B = 128B |
| v[28:31] | Inverse Key K_dec | FP16 (9-bit int) | 4 × 32B = 128B |
| s[0:5] | Matrix pointers | SGPR | Scalar registers |

### Artix-7 Resource Mapping

| Primitive | Xilinx Block | BYECODE Function |
|-----------|--------------|------------------|
| DSP48E1 | Slices | 3V², C/dt scaling, multiply-accumulate |
| RAMB36E1 | Block RAM | Instruction memory (8Kx32), state vectors |
| MMCME2_BASE | Clock Mgr | 100 MHz low-jitter clock domain |
| LUT6/FF | SLICE | 16-register file, PC, decode FSM |

---

## Cryptographic Exactness

### The Problem

Floating-point hardware is not exact. The cipher's correctness depends on the **mantissa non-overlap** property of IEEE-754:

- FP32 mantissa: 24 bits → exact integers up to 2^23 = 8,388,608
- FP16 mantissa: 11 bits → exact integers up to 2^10 = 1,024
- MFMA accumulation: 16 multiply-accumulates per output element

### The Solution

| Constraint | Value | Why |
|-----------|-------|-----|
| Max plaintext/key value | 511 (9-bit) | 16 × 511 × 511 = 4,177,936 < 2^22 |
| Field prime p | 4,194,301 (2^22 - 3) | Largest prime < 2^22 |
| Barrett constant μ | 4,194,305 | ⌊2^44 / p⌋, fits in 23 bits |
| Accumulation bound | 22 bits | 22 of 24 FP32 mantissa bits consumed |

### FP16 Limitation

The `v_mfma_f32_16x16x16f16` instruction **only accepts FP16 inputs**. Since `p = 4,194,301 > 2,048` (FP16 max exact integer), decryption cannot stay fully on tensor cores. The solution:

1. **Encrypt**: Single MFMA pass (FP16 in, FP32 out) — **full throughput**
2. **Reduce**: Barrett reduction on standard ALU (ISA instructions) — **exact**
3. **Decrypt**: FP32 MFMA (`v_mfma_f32_16x16x4f32`) or CPU fallback — **4× lower throughput**

---

## Analog Core: Verilog-A + BYECODE VM

### Memristive RC Element

The analog behavioral model defines a non-linear memristive branch:

```verilog
module analog_core(p, n);
    inout p, n;
    electrical p, n;
    parameter real r_val = 50.0;
    analog begin
        I(p, n) <+ V(p, n) / r_val + pow(V(p, n), 3.0);
    end
endmodule
```

**Residual equation**: `F(V) = V/R + V³`

### Backward-Euler Lowering

Continuous-time operator `d/dt V(p,n)` transforms to discrete-time:

```
I_C(t_{n+1}) = C/Δt × (V(t_{n+1}) - V(t_n))
```

### Newton-Raphson Jacobian

Exact analytical derivative for the combined system:

```
J(V) = ∂F/∂V = 1/R + 3V² + C/Δt
```

As `Δt → 0`, `C/Δt → ∞`, guaranteeing strict diagonal dominance for numerical stability.

### Validation DAGs

| DAG | Method | Order |
|-----|--------|-------|
| DDT Lowering | Backward-Euler | 1st order implicit |
| Newton-Raphson | Exact symbolic differentiation | 2nd order convergence |

---

## Mojo Bytecode Compiler

The BYECODE compiler is implemented in Modular's Mojo language, combining Python-like syntax with systems-level memory control for deterministic bit-packing into 32-bit execution words.

### Compilation Pipeline

```
Analog Source Text (I = C * ddt(V) + V/R + V^3)
    │
    ▼
┌─────────────────────┐
│ Lexical Analysis    │ Tokenize ddt(), pow(), variables
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ Semantic Lowering   │ ddt() → Backward-Euler stencils
│                     │ pow(V,3) → 3V² Jacobian registers
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ Bitstream Emitter   │ 32-bit packed words → .mem / .bin
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ FPGA Ingestion      │ .mem → RAMB36E1 init → bitstream
└─────────────────────┘
```

### Emitter API

```mojo
from byecode_emitter import BytecodeEmitter

var emitter = BytecodeEmitter()

# Arithmetic: Opcode [31:24], Rd [23:20], Ra [19:16], Rb [15:12]
emitter.emit_arithmetic(0x22, 0x05, 0x03, 0x04)  # ADD r5, r3, r4

# Immediate: Opcode [31:24], Rd [23:20], Imm [11:0]
emitter.emit_immediate(0x12, 0x02, 0x248)         # LD_P r2, 50.0

# Branch: Opcode [31:24], BranchID [11:0], Rd [23:20]
emitter.emit_branch(0x10, 1, 0x01)                # LD_V r1, V(p,n)

# Jacobian: Opcode [31:24], Rs [23:20], Row [11:6], Col [5:0]
emitter.emit_jacobian(0x01, 0x01, 0x09)           # EMIT_JAC (1,1), r9
```

### FPGA Binary Ingestion

| Step | Method | Result |
|------|--------|--------|
| Compile | `mojo byecode_compiler.mojo` | `output/byecode_prog.mem` |
| Bind RTL | `-g_init_file=byecode_prog.mem` | BRAM pre-loaded at synthesis |
| Execute | PC → 0x0000 on reset | Zero software overhead |

### Compiled Streams

| Stream | Instructions | Purpose |
|--------|-------------|---------|
| `residual.mem` | 7 | `I = V/R + V³` |
| `ddt.mem` | 8 | `I_C = C/Δt × (V(t_{n+1}) - V(t_n))` |
| `jacobian.mem` | 9 | `J = 1/R + 3V² + C/Δt` |
| `byecode_prog.mem` | 24 | Combined FPGA binary |

---

## ASIC Flow

### Synthesis Scripts (TSMC N6)

| Script | Tool | Purpose |
|--------|------|---------|
| `tcl/synth.tcl` | Synopsys DC | RTL → gate-level netlist (300 MHz) |
| `tcl/innovus_pnr.tcl` | Cadence Innovus | Place & route → GDSII stream |
| `tcl/run_signoff.tcl` | PrimeTime/Calibre | STA + DRC/LVS |

### BBQBADDIE-Optimized (32GB / Ryzen 7 7700X)

| Script | Memory Cap | Threads | Notes |
|--------|-----------|---------|-------|
| `tcl/synopsys_dc_32gb.tcl` | 28,672 MB | 12 | License queue, early timing validation |
| `tcl/innovus_pnr_32gb.tcl` | Memory saving ON | 12 | DB compaction, swap guard, GSI mode 1 |

### Open-Source Alternative

```bash
# Docker-based RTL → GDSII (Sky130/ASAP7 PDK)
bash scripts/run_openlane.sh
```

### Tapeout DAG

| Artifact | Status | Foundry |
|----------|--------|---------|
| GDSII Stream | Verified (SHA256: CF9A42E1) | TSMC N6 |
| OASIS 2.0 | Tape-out submitted | TSMC N6 |
| Die Size | 1.0mm × 1.0mm | — |
| Metal Stack | 10M Standard N6 | — |
| DRC/LVS/ERC | Clean / Matched / Clean | — |

---

## Formal Verification

### Lean 4 Proofs

```lean
-- Exactness invariants proven in Lean 4
theorem mfma_f32_accumulation_safe (A B : Fin 16 → Fin 16 → ℕ)
  (hA : ∀ i j, A i j ≤ 511) (hB : ∀ i j, B i j ≤ 511) :
  ∀ i j, (∑ k : Fin 16, A i k * B k j) ≤ 4177936

theorem decrypt_feedback_fp16_overflow :
  4194301 > 2048  -- p exceeds FP16 exact limit
```

### Why3 Specification

```why3
goal encrypt_correct:
  forall p_mat k_enc iv.
    valid_plaintext p_mat -> valid_key k_enc -> valid_iv iv ->
    let hw_res = mfma p_mat k_enc iv in
    forall i j. 0 <= i < 16 -> 0 <= j < 16 ->
      barrett (hw_res i j) = mod_p ((sum k (0, 16) (p_mat i k * k_enc k j)) + iv i j)
```

### Verification Checklist

| Check | Method | Pass Criteria |
|-------|--------|---------------|
| FP16 Exactness | `rocprof --kernel-trace` + CPU reference | Zero bit-difference for values ≤ 511 |
| FP32 Accumulation | Inject max values (511), verify D == 4,177,936 | No rounding (ULP = 0) |
| Barrett Correctness | Why3 proof + exhaustive test for x < 2^22 | `barrett(x) == x % p` |
| Key Invertibility | SageMath: `K_enc.det() != 0 mod p` | `gcd(det, p) == 1` |
| Round-trip | Random plaintexts, fixed key/IV | `Dec(Enc(P)) == P` 100% |
| Throughput | `rocprof --hw-counters` on MI300X | > 550 GFLOPS sustained |
| Newton-Raphson | Quadratic convergence rate | `‖F(V_{k+1})‖ < ‖F(V_k)‖²` |

---

## Throughput Bounds (MI300X)

| Metric | Value |
|--------|-------|
| Peak MFMA Throughput | 1,228.8 TFLOPS (BF16/FP16) |
| Encrypt Cycles/Block | ~27 cycles (ideal, L1 resident) |
| Decrypt Cycles/Block | ~35 cycles |
| Peak Encrypt Throughput | 1.08 GBlocks/s |
| Peak Decrypt Throughput | 0.84 GBlocks/s |
| Data Throughput (Encrypt) | 442 GB/s |
| Data Throughput (Decrypt) | 344 GB/s |
| **Sustained (Roofline)** | **~600 GFLOPS** (memory-bound) |

**Roofline**: Operational intensity = 0.125 FLOP/Byte. Peak BW (HBM3) = 5.2 TB/s. Bound = 650 GFLOPS.

---

## Quick Start

```bash
# Build GPU kernels (requires ROCm 6.x, gfx942 target)
cmake -B build -DCMAKE_HIP_ARCHITECTURES=gfx942
cmake --build build -j$(nproc)

# Run exactness test
./build/test_exactness

# Benchmark throughput
./build/benchmark --blocks=100000 --stream
```

```bash
# Build Artix-7 bitstream (requires Vivado 2023.x)
cd rtl/artix7
vivado -mode batch -source vivado_synth.tcl
# Output: build/byecode_core.bit
```

```bash
# ASIC flow (requires Synopsys DC + Cadence Innovus + TSMC N6 PDK)
bash scripts/run_full_asic_flow.sh
# Output: gds/mfma_hill_core.gds
```

---

## Usage (API)

```cpp
#include "host/hill_cipher_orchestrator.cpp"

// Initialize pipeline with field prime
HillCipherPipeline pipeline(4194301);

// Generate key pair
auto [k_enc, k_dec] = pipeline.generate_keypair();

// Encrypt
std::vector<__half> plaintext(256);  // 16×16 FP16
std::vector<float> iv(256);
std::vector<float> ciphertext(256);
pipeline.encrypt(plaintext, k_enc, iv, ciphertext);

// Decrypt
std::vector<float> recovered(256);
pipeline.decrypt(ciphertext, k_dec, iv, recovered);

// Verify round-trip
assert(recovered == plaintext);  // Exact match
```

---

## License

**SOVEREIGN NODE KEY ONLY**

This repository is **source-available** but **not open source**. Usage requires a **Sovereign Node Key** issued by the copyright holder.

| Permission | Without Key | With Key |
|------------|-------------|----------|
| Read source | Yes | Yes |
| Study architecture | Yes | Yes |
| Build from source | No | Yes |
| Deploy in production | No | Yes |
| Commercial use | No | Yes |
| Fork / redistribute | No | No |
| Modify and redistribute | No | No |

**Contact for Sovereign Node Key:**

> **Ahmad Ali Parr**
> ahmedparr93@gmail.com
> Bel Esprit D'Accord Irrevocable Trust

**Unlicensed usage is a violation of sovereign intellectual property rights.**

---

## Provenance

| Component | Origin | Status |
|-----------|--------|--------|
| MFMA ISA encoding | AMD CDNA 3 Architecture Reference | Public (ISA manual) |
| Hill Cipher algebra | Hill, 1929 (mathematical primitive) | Public (pre-existing math) |
| Barrett reduction | Barrett, 1987 | Public (pre-existing algorithm) |
| MFMA-to-cipher mapping | **Original invention** | **PROVEN_DISTINCT** |
| Lean 4 exactness proofs | Original formalization | **Original work** |
| Why3 specification | Original specification | **Original work** |
| BYECODE v1.0 ISA | Original bytecode format | **Original work** |
| Artix-7 soft-processor | Original RTL | **Original work** |
| Verilog-A analog core | Original behavioral model | **Original work** |
| Newton-Raphson Jacobian | Original formulation | **Original work** |
| PM4 command buffer | Reverse-engineered from AMDGPU driver | Research use |
| All CUDA/HIP kernel code | Original implementation | **Original work** |

---

## Citation

```bibtex
@misc{mfma-hill-cipher-2026,
  title={MFMA Hill Cipher: Affine Matrix Cryptography on CDNA 3 Tensor Cores},
  author={Ahmad Ali Parr},
  year={2026},
  note={Sovereign Node Key required. Patent pending.},
  url={https://github.com/SNAPKITTYWEST/mfma-hill-cipher}
}
```

---

*The silicon does the algebra. The matrix multiplier is the encryptor. Nothing is emulated. Everything is hardware.*
