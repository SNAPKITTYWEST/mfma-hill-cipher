// byecode_artix7_core.sv — BYECODE v1.0 Soft-Processor for Artix-7
// 16 x FP32 registers, Harvard arch, DSP48E1 mapped ALU
module byecode_artix7_core (
    input logic clk,
    input logic rst_n,
    output logic [31:0] pc,
    input logic [31:0] inst_bus,
    output logic [31:0] data_addr,
    output logic data_we,
    output logic [31:0] data_wdata,
    input logic [31:0] data_rdata
);

    logic [31:0] rf [0:15];
    logic [31:0] alu_out;

    wire [7:0] opcode = inst_bus[31:24];
    wire [3:0] rd = inst_bus[23:20];
    wire [3:0] ra = inst_bus[19:16];
    wire [3:0] rb = inst_bus[15:12];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) pc <= '0;
        else pc <= pc + 4;
    end

    always_comb begin
        unique case (opcode)
            8'h10: alu_out = data_rdata;              // LD_V
            8'h12: alu_out = {16'd0, inst_bus[15:0]}; // LD_P (imm)
            8'h20: alu_out = rf[ra] / rf[rb];         // DIV
            8'h22: alu_out = rf[ra] + rf[rb];         // ADD
            8'h24: alu_out = rf[ra] * rf[rb];         // MUL
            8'h26: alu_out = rf[ra];                   // POW (stub)
            8'h50: alu_out = data_rdata;               // LD_V_PREV
            8'h52: alu_out = {16'd0, inst_bus[15:0]}; // LD_DT
            8'h60: alu_out = rf[ra] - rf[rb];         // SUB
            8'h70: alu_out = rf[ra] * rf[ra];         // SQR
            default: alu_out = rf[ra];
        endcase
    end

    always_ff @(posedge clk) begin
        if (rd != 0 && opcode != 8'h40 && opcode != 8'h74) begin
            rf[rd] <= alu_out;
        end
    end

    // Data memory interface
    assign data_addr = (opcode == 8'h10 || opcode == 8'h50) ?
        {28'd0, inst_bus[11:0]} : 32'd0;
    assign data_we = (opcode == 8'h40);
    assign data_wdata = rf[rd];

endmodule
