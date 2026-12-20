module f1_light_react(
    input  logic        MAX10_CLK1_50,
    input  logic [1:0]  KEY,
    output logic [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4,
    output logic [9:0]  LEDR
);
    logic           tick_ms;
    logic           tick_halfs;
    logic           en_lfsr;
    logic [13:0]    prbs;
    logic [13:0]    delay_n;
    logic [3:0]		bcd0, bcd1, bcd2, bcd3, bcd4;
    logic           start_delay;
    logic           trigger;
    logic           time_out;
    logic           stop;
    logic [13:0]    react_ms;
    logic           en_timer;
    logic           rst_timer;

    assign trigger = ~KEY[1];
    assign stop = ~KEY[0];

    clktick  GEN_MS (.clk(MAX10_CLK1_50), .rst(1'b0), .en(1'b1), .N(16'd49999),  .tick(tick_ms));
    clktick  GEN_HALFS (.clk(MAX10_CLK1_50), .rst(1'b0), .en(tick_ms), .N(16'd499),  .tick(tick_halfs));

    lfsr14  LFSR (.clk(tick_ms), .rst(1'b0), .en(en_lfsr), .data_out(prbs));

    f1_react_fsm  FSM  (.clk(tick_ms), .rst(1'b0), .tick(tick_halfs), .trigger(trigger), .time_out(time_out), .reset_key(stop),
            .en_lfsr(en_lfsr), .start_delay(start_delay), .ledr(LEDR), .en_timer(en_timer), .rst_timer(rst_timer));

    counter14   COUNTER (.clk(tick_ms), .rst(rst_timer), .en(en_timer), 
            .count(react_ms));

    always_comb
        if      (prbs < 14'd250)   delay_n = 14'd250;
        else if (prbs > 14'd16000) delay_n = 16000;
        else                       delay_n = prbs;

    delay_n DELAY (.clk(tick_ms), .rst(1'b0), .N(delay_n), .trigger(start_delay),
            .time_out(time_out));

    bin2bcd_16  BCD_CONVERTER(.x({2'b0, react_ms}),
			.BCD0(bcd0), .BCD1(bcd1), .BCD2(bcd2), .BCD3(bcd3), .BCD4(bcd4));

    hexto7seg DISP0 (.out(HEX0[6:0]), .in(bcd0));
	hexto7seg DISP1 (.out(HEX1[6:0]), .in(bcd1));
	hexto7seg DISP2 (.out(HEX2[6:0]), .in(bcd2));
	hexto7seg DISP3 (.out(HEX3[6:0]), .in(bcd3));
    hexto7seg DISP4 (.out(HEX4[6:0]), .in(bcd4));
	
    
endmodule