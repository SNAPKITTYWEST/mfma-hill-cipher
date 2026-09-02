// byecode_dsp_mac.sv — DSP48E1 Hardware Wrapper for Artix-7
// Maps non-linear scaling (3V^2) and backward-Euler C/dt onto DSP slice
module byecode_dsp_mac (
    input logic clk,
    input logic [31:0] a_in,
    input logic [31:0] b_in,
    input logic op_mode,
    output logic [31:0] p_out
);
    logic [47:0] p_out_full;

    DSP48E1 #(
        .AREG(1), .BREG(1), .CREG(1), .MREG(1), .PREG(1),
        .USE_MULT("MULTIPLY"),
        .ALUMODEREG(0), .OPMODEREG(0)
    ) u_dsp48e1 (
        .CLK(clk),
        .A({13'd0, a_in[17:0]}),
        .B(b_in[17:0]),
        .C(48'h0),
        .PCIN(48'h0),
        .PCOUT(),
        .P(p_out_full),
        .CARRYOUT(),
        .CEALUMODE(1'b1), .CEA1(1'b1), .CEA2(1'b1),
        .CEB1(1'b1), .CEB2(1'b1), .CEC(1'b1), .CECARRYIN(1'b1),
        .CECTRL(1'b1), .CEM(1'b1), .CEP(1'b1),
        .RSTA(1'b0), .RSTB(1'b0), .RSTC(1'b0), .RSTCTRL(1'b0),
        .RSTM(1'b0), .RSTP(1'b0), .RSTALLCARRYIN(1'b0),
        .OPMODE(7'b0000101) // Z=0, Y=0, X=A*B
    );

    assign p_out = p_out_full[31:0];
endmodule
