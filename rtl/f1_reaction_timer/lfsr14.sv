
module lfsr14 (
    input  logic         clk,
    input  logic         rst,
    input  logic         en,
    output logic [13:0]  data_out
);

    logic [13:0] sreg = 14'd1; 

    always_ff @ (posedge clk, posedge rst)
        if (rst)
            sreg <= 14'd1;
        else if (en)
            sreg <= {sreg[12:0], sreg[13] ^ sreg[12] ^ sreg[11] ^ sreg[1]};

    assign data_out = sreg;

endmodule
