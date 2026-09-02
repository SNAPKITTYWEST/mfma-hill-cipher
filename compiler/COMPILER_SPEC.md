# BYECODE v1.0 Mojo Compiler

## Architecture

The BYECODE compiler is implemented in Modular's Mojo language, combining Python-like syntax expressiveness with systems-level memory control for high-performance AST parsing and deterministic bit-packing into 32-bit execution words.

## Compilation Pipeline

```
Analog Source Text (I = C * ddt(V) + V/R + V^3)
    │
    ▼
┌─────────────────────┐
│ Lexical Analysis    │ Tokenize continuous-time operators, variables
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ Semantic Lowering   │ ddt() → Backward-Euler stencils
│                     │ Non-linear derivatives → Jacobian register assigns
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ Bitstream Formatting│ 32-bit hex words → .mem / .bin
└─────────┬───────────┘
          │
          ▼
┌─────────────────────┐
│ FPGA Ingestion      │ .mem → RAMB36E1 init → bitstream
└─────────────────────┘
```

## File Formats

### Memory Initialization File (.mem)
```
@0000
10000001
50000001
60001203
52000004
20003405
```

### Raw Binary (.bin)
Big-endian 32-bit words, no headers.

## FPGA Binary Ingestion

1. **Memory Initialization File** — `.mem` format for Vivado
2. **RTL Binding** — `byecode_bram` via `-g_init_file=byecode_prog.mem`
3. **Execution** — PC starts at 0x0000 on reset release, zero software overhead

## Usage

```bash
# Compile all streams
mojo byecode_compiler.mojo

# Output
output/residual.mem       # Residual stream
output/ddt.mem            # Backward-Euler stream
output/jacobian.mem       # Jacobian stream
output/byecode_prog.mem   # Combined FPGA binary
output/byecode_core.bin   # Raw binary
```
