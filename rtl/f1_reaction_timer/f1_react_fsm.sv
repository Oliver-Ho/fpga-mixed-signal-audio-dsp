module f1_react_fsm (
    input  logic        clk,        
    input  logic        rst,
    input  logic        trigger,     
    input  logic        tick,        
    input  logic        time_out,
    input  logic        reset_key,
    output logic        en_lfsr,
    output logic        start_delay,
    output logic [9:0]  ledr,
    output logic        en_timer,
    output logic        rst_timer
);

    // Define our states
    typedef enum {IDLE, L1, L2, L3, L4, L5, L6, L7, L8, L9, L10, WAIT}  my_state;
    my_state current_state, next_state;

    // state transition
    always_ff @(posedge clk)
        if (rst)    current_state <= IDLE;
        else        current_state <= next_state;

    // next state logic
    always_comb
        case (current_state)
            IDLE:       if (trigger == 1'b1)            next_state = L1;
                        else                            next_state = current_state;
            L1:         if (tick == 1'b1)               next_state = L2;
                        else                            next_state = current_state;
            L2:         if (tick == 1'b1)               next_state = L3;
                        else                            next_state = current_state;
            L3:         if (tick == 1'b1)               next_state = L4;
                        else                            next_state = current_state;
            L4:         if (tick == 1'b1)               next_state = L5;
                        else                            next_state = current_state;
            L5:         if (tick == 1'b1)               next_state = L6;
                        else                            next_state = current_state;
            L6:         if (tick == 1'b1)               next_state = L7;
                        else                            next_state = current_state;
            L7:         if (tick == 1'b1)               next_state = L8;
                        else                            next_state = current_state;
            L8:         if (tick == 1'b1)               next_state = L9;
                        else                            next_state = current_state;
            L9:         if (tick == 1'b1)               next_state = L10;
                        else                            next_state = current_state;
            L10:        if (time_out == 1'b1)           next_state = WAIT;
                        else                            next_state = current_state;
            WAIT:       if (reset_key == 1'b1)          next_state = IDLE;
            else                                        next_state = current_state;
            default:                                    next_state = IDLE;
        endcase

    // output logic
    always_comb
    case (current_state)
        IDLE:    ledr = 10'b00_0000_0000;
        L1:      ledr = 10'b10_0000_0000;
        L2:      ledr = 10'b11_0000_0000;
        L3:      ledr = 10'b11_1000_0000;
        L4:      ledr = 10'b11_1100_0000;
        L5:      ledr = 10'b11_1110_0000;
        L6:      ledr = 10'b11_1111_0000;
        L7:      ledr = 10'b11_1111_1000;
        L8:      ledr = 10'b11_1111_1100;
        L9:      ledr = 10'b11_1111_1110;
        L10:     ledr = 10'b11_1111_1111;
        default: ledr = 10'b00_0000_0000;
    endcase
    assign start_delay = (current_state == L10);
    assign en_lfsr = (current_state != L10);
    assign en_timer = (current_state == WAIT);
    assign rst_timer = (current_state == L1);

endmodule
