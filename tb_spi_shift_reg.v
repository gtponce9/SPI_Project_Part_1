`timescale 1ns / 1ps
module tb_spi_shift_reg;

    localparam CLK_PERIOD = 20;

    reg         sys_clk   = 1'b0;
    reg         sys_rst_n = 1'b0;
    reg         fall_en   = 1'b0;
    reg         rise_en   = 1'b0;
    reg         load      = 1'b0;
    reg  [15:0] tx_data   = 16'h0000;
    reg         miso      = 1'b0;
    reg         latch_rx  = 1'b0;
    wire        mosi;
    wire [15:0] rx_data;

    integer errors = 0;
    integer t0 = 0, i = 0;
    reg [15:0] tx_word = 16'h0000;

    spi_shift_reg dut (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .fall_en   (fall_en),
        .rise_en   (rise_en),
        .load      (load),
        .tx_data   (tx_data),
        .miso      (miso),
        .latch_rx  (latch_rx),
        .mosi      (mosi),
        .rx_data   (rx_data)
    );

    always #(CLK_PERIOD/2) sys_clk = ~sys_clk;

    //--------------------------------------------------------------------------


    // Each task is entered and left at a falling edge of sys_clk.
    task automatic pulse_load(input [15:0] data);
        begin
            tx_data = data;
            load    = 1'b1;
            @(negedge sys_clk);
            load    = 1'b0;
        end
    endtask

    task automatic pulse_fall;
        begin
            fall_en = 1'b1;
            @(negedge sys_clk);
            fall_en = 1'b0;
        end
    endtask

    task automatic pulse_rise;
        begin
            rise_en = 1'b1;
            @(negedge sys_clk);
            rise_en = 1'b0;
        end
    endtask

    task automatic pulse_latch;
        begin
            latch_rx = 1'b1;
            @(negedge sys_clk);
            latch_rx = 1'b0;
        end
    endtask

    //--------------------------------------------------------------------------
    initial begin

        //----------------------------------------------------------------------
        // Test 1: reset
        //----------------------------------------------------------------------
        sys_rst_n = 1'b0;
        repeat (5) @(negedge sys_clk);
        sys_rst_n = 1'b1;
        @(negedge sys_clk);

        //----------------------------------------------------------------------
        // Tests 2 and 3: transmit 0xA5C3 while receiving 0xFF00
        //----------------------------------------------------------------------
        tx_word = 16'hA5C3;                     // 1010_0101_1100_0011
        pulse_load(tx_word);

        for (i = 0; i < 16; i = i + 1) begin
            pulse_fall;                         // bit (15-i) goes onto mosi
            @(negedge sys_clk);                 // gap between the two events
            miso = (i < 8) ? 1'b1 : 1'b0;       // 1 for first 8 rises, 0 for last 8
            pulse_rise;
            @(negedge sys_clk);
        end
        pulse_latch;
        repeat (4) begin
            @(negedge sys_clk);
        end
        // Extra rise_en without latch_rx must not change rx_data
        miso = 1'b1;
        pulse_rise;
        pulse_rise;


        $finish;
    end

endmodule