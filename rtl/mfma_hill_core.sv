// ==============================================================================
// mfma_hill_core.sv — Synthesizable RTL for AMD CDNA 3 (gfx942-equivalent)
// MFMA Hill Cipher: C = P * K_enc + IV | P = (C - IV) * K_dec (mod P)
// Prime: p = 2^22 - 3 = 4194301
// ==============================================================================
module mfma_hill_core #(
    parameter int N = 16,
    parameter int K_DEPTH = 16,
    parameter int P = 4194301,
    parameter int MAX_VAL = 511,
    parameter int ACC_W = 24
) (
    input logic clk,
    input logic rst_n,
    input logic start,
    input logic [1:0] mode, // 0: Encrypt (P*K+IV), 1: Decrypt ((C-IV)*Kdec)
    input logic [31:0] base_addr_p,
    input logic [31:0] base_addr_k,
    input logic [31:0] base_addr_iv,
    input logic [31:0] base_addr_out,
    output logic done,
    // AXI-Lite Master Interface (to HBM/DDR)
    output logic [31:0] axi_araddr,
    output logic axi_arvalid,
    input logic axi_arready,
    input logic [511:0] axi_rdata,
    input logic axi_rvalid,
    output logic axi_rready,
    output logic [31:0] axi_awaddr,
    output logic axi_awvalid,
    input logic axi_awready,
    output logic [511:0] axi_wdata,
    output logic axi_wvalid,
    input logic axi_wready,
    input logic axi_bvalid,
    output logic axi_bready
);

    localparam int TILE_SZ = N*N;
    localparam int VEC_W = 512;
    localparam int ELEMS_PER_BEAT = VEC_W/16;
    localparam int BEATS_PER_TILE = TILE_SZ/ELEMS_PER_BEAT;

    typedef enum logic [2:0] {
        IDLE,
        LOAD_P, LOAD_K, LOAD_IV,
        COMPUTE_ENC, COMPUTE_DEC_SUB, COMPUTE_DEC_MUL,
        STORE_OUT,
        DONE_ST
    } state_e;

    state_e state, nxt_state;
    logic [$clog2(BEATS_PER_TILE):0] beat_cnt;
    logic [1:0] dec_phase;

    logic [15:0] mem_p [0:TILE_SZ-1];
    logic [15:0] mem_k [0:TILE_SZ-1];
    logic [31:0] mem_iv [0:TILE_SZ-1];
    logic [31:0] mem_acc [0:TILE_SZ-1];
    logic [31:0] mem_tmp [0:TILE_SZ-1];

    logic [31:0] mfma_a_f16 [0:1];
    logic [31:0] mfma_b_f16 [0:1];
    logic [31:0] mfma_c_f32 [0:3];
    logic [31:0] mfma_d_f32 [0:3];

    logic axi_read_pending;
    logic [31:0] axi_read_addr;
    logic [5:0] axi_read_id;

    function automatic logic [31:0] f16_to_f32(input logic [15:0] h);
        logic [31:0] f;
        logic sign;
        logic [4:0] exp;
        logic [9:0] mant;
        sign = h[15];
        exp = h[14:10];
        mant = h[9:0];
        if (exp == 5'h1F) f = {sign, 8'hFF, 23'h0};
        else if (exp == 0) f = {sign, 8'h00, {13'd0, mant}};
        else f = {sign, exp + 112, mant, 13'h0};
        return f;
    endfunction

    always_comb begin
        for (int i = 0; i < 4; i++) begin
            logic [31:0] sum;
            sum = mfma_c_f32[i];
            for (int k = 0; k < 4; k++) begin
                logic [31:0] a_f32, b_f32;
                a_f32 = f16_to_f32(mfma_a_f16[k/2][(k%2)*16 +: 16]);
                b_f32 = f16_to_f32(mfma_b_f16[k/2][(k%2)*16 +: 16]);
                sum += a_f32 * b_f32;
            end
            mfma_d_f32[i] = sum;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            done <= 1'b0;
            beat_cnt <= '0;
            axi_read_pending <= 1'b0;
        end else begin
            state <= nxt_state;
            if (state == LOAD_P || state == LOAD_K || state == LOAD_IV) begin
                if (axi_arvalid && axi_arready) beat_cnt <= beat_cnt + 1;
            end else begin
                beat_cnt <= '0;
            end
            if ((state == LOAD_P || state == LOAD_K || state == LOAD_IV) && beat_cnt < BEATS_PER_TILE && !axi_read_pending) begin
                axi_arvalid <= 1'b1;
                case (state)
                    LOAD_P: axi_araddr <= base_addr_p + beat_cnt*64;
                    LOAD_K: axi_araddr <= base_addr_k + beat_cnt*64;
                    LOAD_IV: axi_araddr <= base_addr_iv + beat_cnt*64;
                endcase
                axi_read_pending <= 1'b1;
                axi_read_id <= {state[1:0], beat_cnt[3:0]};
            end else begin
                axi_arvalid <= 1'b0;
            end
            if (axi_rvalid && axi_rready) begin
                axi_rready <= 1'b0;
                axi_read_pending <= 1'b0;
            end else if (axi_read_pending) begin
                axi_rready <= 1'b1;
            end
            if (state == COMPUTE_ENC) begin
                // Pipeline MFMA over K_DEPTH cycles
            end
            done <= (state == DONE_ST);
        end
    end

    always_comb begin
        nxt_state = state;
        unique case (state)
            IDLE: if (start) nxt_state = LOAD_P;
            LOAD_P: if (beat_cnt == BEATS_PER_TILE-1 && axi_rvalid) nxt_state = LOAD_K;
            LOAD_K: if (beat_cnt == BEATS_PER_TILE-1 && axi_rvalid) nxt_state = LOAD_IV;
            LOAD_IV: if (beat_cnt == BEATS_PER_TILE-1 && axi_rvalid) nxt_state = (mode==0) ? COMPUTE_ENC : COMPUTE_DEC_SUB;
            COMPUTE_ENC: nxt_state = STORE_OUT;
            COMPUTE_DEC_SUB: nxt_state = COMPUTE_DEC_MUL;
            COMPUTE_DEC_MUL: nxt_state = STORE_OUT;
            STORE_OUT: nxt_state = DONE_ST;
            DONE_ST: nxt_state = IDLE;
        endcase
    end

endmodule
