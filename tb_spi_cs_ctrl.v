`timescale 1ns / 1ps

module tb_spi_cs_ctrl;

    localparam CLK_PERIOD = 20;

    reg  sys_clk     = 1'b0;
    reg  sys_rst_n   = 1'b0;
    reg  assert_cs   = 1'b0;
    reg  deassert_cs = 1'b0;
    wire cs_n;


    spi_cs_ctrl dut (
        .sys_clk     (sys_clk),
        .sys_rst_n   (sys_rst_n),
        .assert_cs   (assert_cs),
        .deassert_cs (deassert_cs),
        .cs_n        (cs_n)
    );

    always #(CLK_PERIOD/2) sys_clk = ~sys_clk;

    //--------------------------------------------------------------------------


    // One-cycle pulses: entered and left at a falling edge
    task automatic pulse_assert;
        begin
            assert_cs = 1'b1;
            @(negedge sys_clk);
            assert_cs = 1'b0;
        end
    endtask

    task automatic pulse_deassert;
        begin
            deassert_cs = 1'b1;
            @(negedge sys_clk);
            deassert_cs = 1'b0;
        end
    endtask

    //--------------------------------------------------------------------------
    initial begin


        //----------------------------------------------------------------------
        // Test 1: reset
        //----------------------------------------------------------------------
        sys_rst_n = 1'b0;
        repeat (5) begin
            @(negedge sys_clk);
        end
        sys_rst_n = 1'b1;

        //----------------------------------------------------------------------
        // Test 2: assert_cs
        //----------------------------------------------------------------------
        pulse_assert;                           // sampled by the next rising edge


        //----------------------------------------------------------------------
        // Test 3: deassert_cs
        //----------------------------------------------------------------------
 
        pulse_deassert;


        //----------------------------------------------------------------------
        // Test 4 (extra): simultaneous requests, deassert wins
        //----------------------------------------------------------------------
        assert_cs   = 1'b1;
        deassert_cs = 1'b1;
        @(negedge sys_clk);
        assert_cs   = 1'b0;
        deassert_cs = 1'b0;
        pulse_assert;
        assert_cs   = 1'b1;
        deassert_cs = 1'b1;
        @(negedge sys_clk);
        assert_cs   = 1'b0;
        deassert_cs = 1'b0;

        //----------------------------------------------------------------------
        // Test 5 (extra): repeated requests
        //----------------------------------------------------------------------
        pulse_assert;
        pulse_assert;
        pulse_deassert;
        pulse_deassert;

        //----------------------------------------------------------------------
        // Test 6 (extra): reset while low
        //----------------------------------------------------------------------
        pulse_assert;
        sys_rst_n = 1'b0;
        @(negedge sys_clk);
        sys_rst_n = 1'b1;

        //----------------------------------------------------------------------

        $finish;
    end

endmodule