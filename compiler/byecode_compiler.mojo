from byecode_emitter import BytecodeEmitter

fn compile_residual() -> BytecodeEmitter:
    var emitter = BytecodeEmitter()

    # I = V/R + V^3 (analog_core.va lowering)
    emitter.emit_branch(0x10, 1, 0x01)        # LD_V r1, V(p,n)
    emitter.emit_immediate(0x12, 0x02, 0x248) # LD_P r2, 50.0 (0x4248 truncated)
    emitter.emit_arithmetic(0x20, 0x03, 0x01, 0x02)  # DIV r3, r1, r2
    emitter.emit_branch(0x10, 1, 0x01)        # LD_V r1, V(p,n) (reload)
    emitter.emit_immediate(0x26, 0x04, 3)     # POW r4, r1, 3.0
    emitter.emit_arithmetic(0x22, 0x05, 0x03, 0x04)  # ADD r5, r3, r4
    emitter.emit_branch(0x40, 1, 0x05)        # ST_I I(p,n), r5

    return emitter

fn compile_ddt() -> BytecodeEmitter:
    var emitter = BytecodeEmitter()

    # I_C = C/dt * (V(t_{n+1}) - V(t_n))
    emitter.emit_branch(0x10, 1, 0x01)        # LD_V r1, V(t_{n+1})
    emitter.emit_branch(0x50, 1, 0x02)        # LD_V_PREV r2, V(t_n)
    emitter.emit_arithmetic(0x60, 0x03, 0x01, 0x02)  # SUB r3, r1, r2
    emitter.emit_immediate(0x52, 0x04, 0x3F8) # LD_DT r4, 1.0us
    emitter.emit_arithmetic(0x20, 0x05, 0x03, 0x04)  # DIV r5, r3, r4
    emitter.emit_immediate(0x12, 0x06, 0x3F8) # LD_P r6, C=1.0
    emitter.emit_arithmetic(0x24, 0x07, 0x05, 0x06)  # MUL r7, r5, r6
    emitter.emit_branch(0x40, 1, 0x07)        # ST_I I(p,n), r7

    return emitter

fn compile_jacobian() -> BytecodeEmitter:
    var emitter = BytecodeEmitter()

    # J = 1/R + 3V^2 + C/dt
    emitter.emit_branch(0x10, 1, 0x01)        # LD_V r1, V(t_{n+1})
    emitter.emit_arithmetic(0x70, 0x02, 0x01, 0x01)  # SQR r2, r1 (V^2)
    emitter.emit_immediate(0x12, 0x04, 0x404) # LD_P r4, 3.0
    emitter.emit_arithmetic(0x24, 0x05, 0x02, 0x04)  # MUL r5, r2, r4 (3V^2)
    emitter.emit_immediate(0x12, 0x06, 0x3CA) # LD_P r6, 1/R=0.02
    emitter.emit_immediate(0x12, 0x07, 0x497) # LD_P r7, C/dt=1e6
    emitter.emit_arithmetic(0x22, 0x08, 0x06, 0x05)  # ADD r8, r6, r5
    emitter.emit_arithmetic(0x22, 0x09, 0x08, 0x07)  # ADD r9, r8, r7
    emitter.emit_jacobian(0x01, 0x01, 0x09)   # EMIT_JAC row=1 col=1 rs=r9

    return emitter

fn main() raises:
    print("=== BYECODE v1.0 Mojo Compiler ===")

    # Compile residual stream
    var residual = compile_residual()
    residual.write_mem_file("output/residual.mem")
    residual.write_bin_file("output/residual.bin")
    print("Residual stream: " + str(len(residual.stream)) + " instructions")

    # Compile DDT stream
    var ddt = compile_ddt()
    ddt.write_mem_file("output/ddt.mem")
    ddt.write_bin_file("output/ddt.bin")
    print("DDT stream: " + str(len(ddt.stream)) + " instructions")

    # Compile Jacobian stream
    var jacobian = compile_jacobian()
    jacobian.write_mem_file("output/jacobian.mem")
    jacobian.write_bin_file("output/jacobian.bin")
    print("Jacobian stream: " + str(len(jacobian.stream)) + " instructions")

    # Combined binary for FPGA ingestion
    var combined = compile_residual()
    var ddt_stream = compile_ddt()
    var jac_stream = compile_jacobian()

    for i in range(len(ddt_stream.stream)):
        combined.stream.append(ddt_stream.stream[i])
    for i in range(len(jac_stream.stream)):
        combined.stream.append(jac_stream.stream[i])

    combined.write_mem_file("output/byecode_prog.mem")
    combined.write_bin_file("output/byecode_core.bin")
    print("Combined binary: " + str(len(combined.stream)) + " instructions")
    print("Output: output/byecode_prog.mem, output/byecode_core.bin")
