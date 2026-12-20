module variable_echo(
    input  logic         sysclk,
    input  logic         data_valid,
    input  logic [9:0]   data_in,
    input  logic [9:0]   SW,
    output logic [9:0]   data_out,
    output logic [6:0]   HEX0, HEX1, HEX2
);

    parameter ADC_OFFSET = 10'd512;
    parameter DAC_OFFSET = 10'd512;

    logic [9:0]  x, y;
    logic [8:0]  q;
    logic        enable;
    logic [12:0] rdaddr, wraddr;
    logic        dv_prev;
    logic        dv_fall;
    logic [19:0] delay;
    logic [3:0]  BCD0, BCD1, BCD2, BCD3, BCD4;

    assign x = data_in - ADC_OFFSET;
    assign y = x - {q[8], q};
    assign delay = SW * 10'd819;
    assign wraddr = rdaddr + {SW, 3'b000};

    pulse_gen PULSE (.clk(sysclk), .rst(1'b0), .in(data_valid),
            .pulse(enable));

    always_ff @(posedge sysclk)     //saves the previous value of data_valid
        dv_prev <= data_valid;

    assign dv_fall = dv_prev & ~data_valid; //dv_fall is HIGH for one tick after a falling data_valid edge

    counter13 CTR13 (.clk(sysclk), .rst(1'b0), .en(dv_fall),
            .count(rdaddr)
    );

    ram2ports DELAY_RAM (.clk(sysclk), .wr_en(enable), .rd_en(enable), .wr_addr(wraddr), .rd_addr(rdaddr), .din(y[9:1]),
            .dout(q)
    );

    always_ff @(posedge sysclk)
        if (enable) data_out <= y + DAC_OFFSET;

    bin2bcd_16 BCD16 (.x({6'b0, delay[19:10]}),
            .BCD0(BCD0), .BCD1(BCD1), .BCD2(BCD2), .BCD3(), .BCD4()
    );

    hexto7seg SEG0 (.out(HEX0), .in(BCD0));
    hexto7seg SEG1 (.out(HEX1), .in(BCD1));
    hexto7seg SEG2 (.out(HEX2), .in(BCD2));

endmodule
