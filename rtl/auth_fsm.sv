`timescale 1ns/1ps
module auth_fsm #(
    parameter int NONCE_W       = 32,
    parameter int RESP_W        = 16,
    parameter int HASH_W        = 64,
    parameter int WINDOW_CYCLES = 1024
)(
    input  logic               clk,
    input  logic               rst_n,
    input  logic               start,
    input  logic [NONCE_W-1:0] nonce,
    input  logic [RESP_W-1:0]  puf_resp,
    output logic               ro_en,
    output logic               clear,
    output logic               sample,
    output logic [HASH_W-1:0]  response_hash,
    output logic               done,
    output logic               error
);
    typedef enum logic [2:0] {
        IDLE, RO_ON, SAMPLE_ST, SAMPLE_WAIT, MASK, HASH, DONE, ERR
    } state_t;

    state_t state;
    logic [$clog2(WINDOW_CYCLES+1)-1:0] timer;
    logic [HASH_W-1:0] hash_in_c, hash_out_i;
    logic [RESP_W-1:0] masked_c, permuted_c;
    logic [NONCE_W-1:0] last_nonce;
    logic nonce_seen;

    light_hash #(.IN_W(HASH_W), .OUT_W(HASH_W)) u_hash (
        .din(hash_in_c),
        .dout(hash_out_i)
    );

    always_comb begin
        masked_c   = puf_resp ^ nonce[RESP_W-1:0];
        permuted_c = {masked_c[RESP_W/2-1:0], masked_c[RESP_W-1:RESP_W/2]};
        hash_in_c  = {{(HASH_W-RESP_W-NONCE_W){1'b0}}, permuted_c, nonce};
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            timer <= '0;
            ro_en <= 1'b0;
            clear <= 1'b1;
            sample <= 1'b0;
            done <= 1'b0;
            error <= 1'b0;
            response_hash <= '0;
            last_nonce <= '0;
            nonce_seen <= 1'b0;
        end else begin
            done <= 1'b0;
            sample <= 1'b0;

            case (state)
                IDLE: begin
                    ro_en <= 1'b0;
                    clear <= 1'b1;
                    error <= 1'b0;
                    if (start) begin
                        if (nonce_seen && (nonce == last_nonce)) begin
                            error <= 1'b1;
                            state <= ERR;
                        end else begin
                            nonce_seen <= 1'b1;
                            last_nonce <= nonce;
                            timer <= '0;
                            clear <= 1'b0;
                            state <= RO_ON;
                        end
                    end
                end

                RO_ON: begin
                    ro_en <= 1'b1;
                    clear <= 1'b0;
                    if (timer == WINDOW_CYCLES-1) begin
                        timer <= '0;
                        state <= SAMPLE_ST;
                    end else begin
                        timer <= timer + 1'b1;
                    end
                end

                SAMPLE_ST: begin
                    ro_en <= 1'b0;
                    sample <= 1'b1;
                    state <= SAMPLE_WAIT;
                end

                SAMPLE_WAIT: begin
                    sample <= 1'b0;
                    state <= MASK;
                end

                MASK: begin
                    state <= HASH;
                end

                HASH: begin
                    response_hash <= hash_out_i;
                    state <= DONE;
                end

                DONE: begin
                    done <= 1'b1;
                    if (!start) state <= IDLE;
                end

                ERR: begin
                    error <= 1'b1;
                    if (!start) state <= IDLE;
                end

                default: state <= ERR;
            endcase
        end
    end
endmodule
