`timescale 1ns / 1ps
module tb_spi_fsm;

    localparam CLK_PERIOD = 20;
    localparam HALF       = 3;   

    reg  sys_clk   = 1'b0;
    reg  sys_rst_n = 1'b0;
    reg  spi_en    = 1'b0;
    reg  start     = 1'b0;
    reg  fall_en   = 1'b0;
    reg  rise_en   = 1'b0;
    wire sclk, clk_div_en, load, latch_rx, assert_cs, deassert_cs, busy, done;


    spi_fsm dut (
        .sys_clk     (sys_clk),
        .sys_rst_n   (sys_rst_n),
        .spi_en      (spi_en),
        .start       (start),
        .fall_en     (fall_en),
        .rise_en     (rise_en),
        .sclk        (sclk),
        .clk_div_en  (clk_div_en),
        .load        (load),
        .latch_rx    (latch_rx),
        .assert_cs   (assert_cs),
        .deassert_cs (deassert_cs),
        .busy        (busy),
        .done        (done)
    );

    always #(CLK_PERIOD/2) sys_clk = ~sys_clk;

    //--------------------------------------------------------------------------
    // Simple testbench counter that emulates spi_clk_div (fall_en first)
    //--------------------------------------------------------------------------
    reg [3:0] dcnt   = 4'd0;
    reg       dphase = 1'b0;
    always @(posedge sys_clk) begin
        if (!sys_rst_n || !clk_div_en) begin
            dcnt    <= 4'd0;
            dphase  <= 1'b0;
            fall_en <= 1'b0;
            rise_en <= 1'b0;
        end else begin
            fall_en <= 1'b0;
            rise_en <= 1'b0;
            if (dcnt == HALF-1) begin
                dcnt   <= 4'd0;
                dphase <= ~dphase;
                if (!dphase) fall_en <= 1'b1;
                else         rise_en <= 1'b1;
            end else begin
                dcnt <= dcnt + 4'd1;
            end
        end
    end

    //--------------------------------------------------------------------------
    // Event counters (sampled on the rising edge, i.e. the value of the
    // previous cycle, so each one-cycle pulse is counted once)
    //--------------------------------------------------------------------------
    integer load_cnt = 0, assert_cnt = 0, latch_cnt = 0, deassert_cnt = 0, done_cnt = 0;
    integer fall_cnt = 0, rise_cnt = 0;

    always @(posedge sys_clk) begin
        if (load === 1'b1) 
            load_cnt = load_cnt + 1;
            
        if (assert_cs === 1'b1)
            assert_cnt = assert_cnt + 1;
            
        if (latch_rx === 1'b1)
            latch_cnt = latch_cnt + 1;
            
        if (deassert_cs === 1'b1)
            deassert_cnt = deassert_cnt + 1;
            
        if (done === 1'b1)
            done_cnt = done_cnt + 1;
    end
    always @(negedge sclk) fall_cnt = fall_cnt + 1;
    always @(posedge sclk) rise_cnt = rise_cnt + 1;

    task automatic clear_counts;
        begin
            load_cnt = 0;
            assert_cnt = 0;
            latch_cnt = 0; 
            deassert_cnt = 0;
            done_cnt = 0;
            fall_cnt = 0;
            rise_cnt = 0;
        end
    endtask

    //--------------------------------------------------------------------------
    // Continuous monitor: sclk must follow fall_en / rise_en one cycle later
    //--------------------------------------------------------------------------
    reg mon_en = 1'b0;
    reg pf = 1'b0, pr = 1'b0, pbusy = 1'b0, pdone = 1'b0;



    always @(negedge sys_clk) begin
        if (mon_en) begin
            if (pr)                    
            if (pf && pbusy && !pdone) 
            if (!busy)                 
            if (done === 1'b1);
        end
        pf = fall_en; pr = rise_en; pbusy = busy; pdone = done;
    end

    task automatic enable_mon;
        begin
            pf = 1'b0; pr = 1'b0; pbusy = 1'b0; pdone = 1'b0;
            mon_en = 1'b1;
        end
    endtask

    //--------------------------------------------------------------------------


    // Entered and left at a falling edge. On return the DUT has just sampled
    // start, so we are looking at the first cycle after the request.
    task automatic pulse_start;
        begin
            start = 1'b1;
            @(negedge sys_clk);
            start = 1'b0;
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

        clear_counts;
        enable_mon;
        repeat (10) begin                       // stays idle with no start
            @(negedge sys_clk);
        end

        //----------------------------------------------------------------------
        // Test 2: start with spi_en = 1 -> TRANSFER
        //----------------------------------------------------------------------
        clear_counts;
        spi_en = 1'b1;
        pulse_start;                            // now in first cycle of TRANSFER

        @(negedge sys_clk);

        // Let SCLK toggle: wait for the first falling and rising edges
        while (sclk !== 1'b0) @(negedge sys_clk);
        while (sclk !== 1'b1) @(negedge sys_clk);

        //----------------------------------------------------------------------
        // Test 3: 16th rise_en -> DONE
        //----------------------------------------------------------------------
        repeat (10) begin
            @(negedge sys_clk);
        end

        clear_counts;
        pulse_start;
        repeat (20) @(negedge sys_clk);
        pulse_start;                            // start while busy (TRANSFER)
        pulse_start;                            // start during DONE (busy still high)

        repeat (60) begin
            @(negedge sys_clk);
        end


        clear_counts;
        spi_en = 1'b0;
        pulse_start;
        repeat (30) begin
            @(negedge sys_clk);
        end

        clear_counts;
        spi_en = 1'b1;
        pulse_start;
        repeat (5) @(negedge sys_clk);
        spi_en = 1'b0;                          // only sampled at start
        repeat (10) @(negedge sys_clk);

        mon_en = 1'b0;
        spi_en = 1'b1;
        pulse_start;
        repeat (100) @(negedge sys_clk);


        //----------------------------------------------------------------------
        $finish;
    end

endmodule