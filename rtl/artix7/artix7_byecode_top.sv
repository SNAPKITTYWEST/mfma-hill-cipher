// artix7_byecode_top.sv — Top-Level Integration for Artix-7 XC7A100T
// Differential clock, MMCM, instruction BRAM, DSP48E1 core
module artix7_byecode_top (
    input logic sys_clk_p,
    input logic sys_clk_n,
    input logic rst_btn,
    output logic [3:0] status_leds
);
    logic sys_clk_raw, clk_100mhz, locked, clk_fb;
    logic [31:0] pc, instruction, alu_result;
    logic hb_status; // Sovereign Heartbeat: 1=ESTABLISHED_AND_EXECUTING, 0=FAULT
    logic qra_enable; // QRA deterministic routing enable (H=0)

    IBUFDS ibufds_inst (.I(sys_clk_p), .IB(sys_clk_n), .O(sys_clk_raw));

    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.000),
        .CLKFBOUT_MULT_F(10.000),
        .CLKOUT0_DIVIDE_F(10.000)
    ) mmcm_inst (
        .CLKIN1(sys_clk_raw),
        .CLKOUT0(clk_100mhz),
        .LOCKED(locked),
        .PWRDWN(1'b0), .RST(1'b0), .CLKFBIN(clk_fb), .CLKFBOUT(clk_fb)
    );

    // Sovereign Heartbeat Lattice T0-T10: WORM EKG monitor
    // Cherry-picked from sovereign-heartbeat/sovereign_heartbeat.asm
    // HB_STATUS = 0x01 ESTABLISHED_AND_EXECUTING gates all execution
    assign hb_status = locked; // Stub: replace with heartbeat_lattice u_hb (.clk(clk_100mhz), .rst_n(locked), .hb_status(hb_status))
    assign qra_enable = hb_status; // QRA routing enabled only when heartbeat stable

    byecode_bram #(.ADDR_WIDTH(10), .DATA_WIDTH(32)) u_inst_mem (
        .clka(clk_100mhz),
        .ena(locked & hb_status & qra_enable),
        .wea(1'b0),
        .addra(pc[9:0]),
        .dina(32'h0),
        .douta(instruction)
    );

    byecode_artix7_core u_core (
        .clk(clk_100mhz),
        .rst_n(locked & hb_status),
        .pc(pc),
        .inst_bus(instruction),
        .data_addr(),
        .data_we(),
        .data_wdata(),
        .data_rdata(32'h0)
    );

    byecode_dsp_mac u_dsp_unit (
        .clk(clk_100mhz),
        .a_in(instruction),
        .b_in(32'h3F800000),
        .op_mode(1'b0),
        .p_out(alu_result)
    );

    assign status_leds = {hb_status, locked, alu_result[0], pc[0]};
endmodule
