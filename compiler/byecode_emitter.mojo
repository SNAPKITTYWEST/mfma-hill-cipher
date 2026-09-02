from memory import List

struct BytecodeEmitter:
    var stream: List[UInt32]

    fn __init__(mut self):
        self.stream = List[UInt32]()

    @always_inline
    fn emit_arithmetic(mut self, opcode: UInt8, rd: UInt8, ra: UInt8, rb: UInt8) -> None:
        # Packs Opcode [31:24], Rd [23:20], Ra [19:16], Rb [15:12], Unused [11:0]
        var word: UInt32 = (UInt32(opcode) << 24) | \
                           (UInt32(rd) << 20) | \
                           (UInt32(ra) << 16) | \
                           (UInt32(rb) << 12)
        self.stream.append(word)

    @always_inline
    fn emit_immediate(mut self, opcode: UInt8, rd: UInt8, imm: UInt16) -> None:
        # Packs Opcode [31:24], Rd [23:20], Imm [11:0]
        var word: UInt32 = (UInt32(opcode) << 24) | \
                           (UInt32(rd) << 20) | \
                           UInt32(imm & 0xFFF)
        self.stream.append(word)

    @always_inline
    fn emit_branch(mut self, opcode: UInt8, branch_id: UInt8, rd: UInt8) -> None:
        # Packs Opcode [31:24], Rd [23:20], BranchID [11:0]
        var word: UInt32 = (UInt32(opcode) << 24) | \
                           (UInt32(rd) << 20) | \
                           UInt32(branch_id)
        self.stream.append(word)

    @always_inline
    fn emit_jacobian(mut self, row: UInt16, col: UInt16, rs: UInt8) -> None:
        # Packs Opcode [31:24], Rs [23:20], Row [11:6], Col [5:0]
        var word: UInt32 = (UInt32(0x74) << 24) | \
                           (UInt32(rs) << 20) | \
                           (UInt32(row & 0x3F) << 6) | \
                           UInt32(col & 0x3F)
        self.stream.append(word)

    fn to_hex(self) -> String:
        var result = String()
        for i in range(len(self.stream)):
            result += hex(self.stream[i]) + "\n"
        return result

    fn write_mem_file(self, path: String) -> None:
        var f = open(path, "w")
        f.write("@0000\n")
        for i in range(len(self.stream)):
            f.write(hex(self.stream[i]) + "\n")
        f.close()

    fn write_bin_file(self, path: String) -> None:
        var f = open(path, "wb")
        for i in range(len(self.stream)):
            var word = self.stream[i]
            f.write_bytes(bytes([
                (word >> 24) & 0xFF,
                (word >> 16) & 0xFF,
                (word >> 8) & 0xFF,
                word & 0xFF,
            ]))
        f.close()
