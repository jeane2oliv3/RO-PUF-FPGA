`timescale 1ns/1ps
module ring_oscillator #(
    parameter int STAGES = 3
)(
    input  logic en,
    output logic ro_out
);
`ifdef SIMULATION
    logic osc;
    initial osc = 1'b0;
    always #1 osc = en ? ~osc : 1'b0;
    assign ro_out = osc;
`else
    (* altera_attribute = "-name KEEP ON" *) logic [STAGES-1:0] inv;
    assign inv[0] = en ? ~inv[STAGES-1] : 1'b0;

    generate
        for (genvar i = 1; i < STAGES; i++) begin : g_inv
            (* altera_attribute = "-name KEEP ON" *)
            assign inv[i] = ~inv[i-1];
        end
    endgenerate

    assign ro_out = inv[STAGES-1];
`endif
endmodule
