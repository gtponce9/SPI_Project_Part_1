`timescale 1ns / 1ps
module tb_spi_master;

    localparam CLK_PERIOD = 20;     // 50 MHz

    reg         sys_clk   = 1'b0;
    reg         sys_rst_n = 1'b0;
    reg         spi_en    = 1'b0;
    reg  [7:0]  clk_div   = 8'd2;
    reg         start     = 1'b0;
    reg  [15:0] tx_data   = 16'h0000;
    reg         miso      = 1'b0;
    wire        cs_n, sclk, mosi, busy, done;
    wire [15:0] rx_data;

    spi_master dut (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .spi_en    (spi_en),
        .clk_div   (clk_div),
        .start     (start),
        .tx_data   (tx_data),
        .miso      (miso),
        .cs_n      (cs_n),
        .sclk      (sclk),
        .mosi      (mosi),
        .rx_data   (rx_data),
        .busy      (busy),
        .done      (done)
    );

    always #(CLK_PERIOD/2) sys_clk = ~sys_clk;

    //--------------------------------------------------------------------------
    // SPI slave / ADC model
    //   - drives the next bit of miso_frame (MSB first) on every SCLK falling
    //     edge while cs_n is low
    //   - samples mosi on every SCLK rising edge while cs_n is low into
    //     slave_rx, so the received word can be seen in the waveform
    //--------------------------------------------------------------------------
    reg  [15:0] miso_frame    = 16'h0000;   // word the slave shifts out
    reg  [15:0] slave_rx      = 16'h0000;   // shift register of received bits
    reg  [15:0] last_slave_rx = 16'h0000;   // word captured at the end of a transfer
    integer     fall_idx      = 0;
    integer     rise_idx      = 0;
    reg         model_en      = 1'b0;

    always @(negedge sclk) begin
        if (model_en && cs_n === 1'b0) begin
            if (fall_idx < 16) miso <= miso_frame[15 - fall_idx];
            fall_idx = fall_idx + 1;
        end
    end

    always @(posedge sclk) begin
        if (model_en && cs_n === 1'b0) begin
            if (rise_idx < 16) slave_rx = {slave_rx[14:0], mosi};
            rise_idx = rise_idx + 1;
        end
    end

    always @(posedge cs_n) begin
        if (model_en) begin
            last_slave_rx = slave_rx;
            fall_idx = 0;
            rise_idx = 0;
            miso <= 1'b0;
        end
    end

    //--------------------------------------------------------------------------
    // Stimulus helpers (entered and left at a falling edge of sys_clk)
    //--------------------------------------------------------------------------
    task automatic pulse_start;
        begin
            start = 1'b1;
            @(negedge sys_clk);
            start = 1'b0;
        end
    endtask

    task automatic setup_transfer(input [15:0] tx, input [15:0] frame, input integer div);
        begin
            clk_div    = div;
            tx_data    = tx;
            miso_frame = frame;
            spi_en     = 1'b1;
        end
    endtask

    // Complete transfer; returns one cycle after done, when rx_data is valid
    task automatic run_transfer(input [15:0] tx, input [15:0] frame, input integer div);
        begin
            setup_transfer(tx, frame, div);
            pulse_start;
            @(negedge done);            // done pulse has ended
            @(negedge sys_clk);         // rx_data is now valid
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
        model_en = 1'b1;

        //----------------------------------------------------------------------
        // Test 2: full 16-bit transfer of 0xA5C3, clk_div = 2 (miso held low)
        //----------------------------------------------------------------------
        run_transfer(16'hA5C3, 16'h0000, 2);
        repeat (10) @(posedge sys_clk);

        //----------------------------------------------------------------------
        // Test 3: ADC-style frame 0x1940 (0xCA in bits [12:5])
        //----------------------------------------------------------------------
        run_transfer(16'h0000, 16'h1940, 2);
        repeat (10) @(posedge sys_clk);

        //----------------------------------------------------------------------
        // Test 4: start while busy
        //----------------------------------------------------------------------
        setup_transfer(16'hA5C3, 16'h1940, 2);
        pulse_start;
        repeat (15) @(negedge sys_clk);
        pulse_start;                    // ignored (TRANSFER)
        tx_data = 16'hFFFF;             // must not disturb the transfer
        @(posedge done);
        @(negedge sys_clk);             // middle of the DONE cycle, busy still high
        pulse_start;                    // ignored (DONE)
        repeat (50) @(negedge sys_clk); // no second transfer should begin

        //----------------------------------------------------------------------
        // Test 5: two back-to-back transfers with an idle gap
        //----------------------------------------------------------------------
        run_transfer(16'h5A3C, 16'h2D60, 2);
        repeat (6) @(negedge sys_clk);  // idle period (at least 5 clock cycles)
        run_transfer(16'hC35A, 16'h0AA0, 2);
        repeat (6) @(negedge sys_clk);

        //----------------------------------------------------------------------
        // Test 6: spi_en = 0 blocks start
        //----------------------------------------------------------------------
        spi_en = 1'b0;
        pulse_start;
        repeat (30) @(negedge sys_clk);

        $finish;
    end

endmodule