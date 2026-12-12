`timescale 1ns / 1ps
module tb_spi_clk_div;

    localparam CLK_PERIOD = 20;     // 50 MHz

    reg        sys_clk   = 1'b0;
    reg        sys_rst_n = 1'b0;
    reg  [7:0] clk_div   = 8'd2;
    reg        en        = 1'b0;
    wire       fall_en;
    wire       rise_en;


    spi_clk_div dut (
        .sys_clk   (sys_clk),
        .sys_rst_n (sys_rst_n),
        .clk_div   (clk_div),
        .en        (en),
        .fall_en   (fall_en),
        .rise_en   (rise_en)
    );

    always #(CLK_PERIOD/2) sys_clk = ~sys_clk;

    //--------------------------------------------------------------------------
    task automatic run_pattern(input integer div, input integer n);
        integer k, half, nf, nr;
        reg exp_f, exp_r;
        begin
            half = div + 1;
            nf = 0;
            nr = 0;
            for (k = 1; k <= n; k = k + 1) begin
                @(negedge sys_clk);
                exp_f = ((k % (2*half)) == half);
                exp_r = ((k % (2*half)) == 0);
                if (fall_en === 1'b1) nf = nf + 1;
                if (rise_en === 1'b1) nr = nr + 1;
            end
        end
    endtask


    //--------------------------------------------------------------------------
    initial begin

        //5 resets
        sys_rst_n = 1'b0;
        en        = 1'b0;
        clk_div   = 8'd2;
        repeat (5) begin
            @(negedge sys_clk);
        end
        sys_rst_n = 1'b1;                       
        repeat (3) begin
            @(negedge sys_clk);
        end

        //----------------------------------------------------------------------
        // Test 2: clk_div = 2, en = 1
        //----------------------------------------------------------------------
        clk_div = 8'd2;
        en = 1'b1;
        run_pattern(2, 24);                     // 4 fall/rise pairs, 3 cycles apart

        //----------------------------------------------------------------------
        // Test 3: en 1 -> 0 while phase = 1 and counter is mid-count
        //----------------------------------------------------------------------
        en = 1'b0;
        repeat (5) begin
        @(negedge sys_clk);
        end
        en = 1'b1;
        clk_div = 8'd2;
        run_pattern(2, 4);                      // fall at k=3, counter = 1 at k=4
        en = 1'b0;                              // disable mid-count
        repeat (5) begin
        @(negedge sys_clk);
        end
        en = 1'b1;                              // re-enable: must start with fall_en
        run_pattern(2, 12);

        //----------------------------------------------------------------------
        // Test 4: clk_div = 0 -> pulse every cycle, alternating
        //----------------------------------------------------------------------
        en = 1'b0;
        repeat (2) @(negedge sys_clk);
        clk_div = 8'd0;
        en = 1'b1;
        run_pattern(0, 24);
  


        en = 1'b0;
        repeat (5) begin
        @(negedge sys_clk);
        end
        en = 1'b1;
        clk_div = 8'd0;
        run_pattern(0, 4);                      // fall at k=3, counter = 1 at k=4
        en = 1'b0;                              // disable mid-count
        repeat (5) begin
        @(negedge sys_clk);
        end
        en = 1'b1;                              // re-enable: must start with fall_en
        run_pattern(0, 12);


        //----------------------------------------------------------------------
        $finish;
    end

endmodule