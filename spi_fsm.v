`timescale 1ns / 1ps

module spi_fsm (
    input  wire sys_clk,
    input  wire sys_rst_n,
    input  wire spi_en,
    input  wire start,
    input  wire fall_en,
    input  wire rise_en,
    output reg  sclk,
    output reg  clk_div_en,
    output reg  load,
    output reg  latch_rx,
    output reg  assert_cs,
    output reg  deassert_cs,
    output reg  busy,
    output reg  done
);

    localparam [1:0] IDLE     = 2'd0,
                     TRANSFER = 2'd1,
                     DONE     = 2'd2;

    reg [1:0] state;
    reg [4:0] bit_cnt;

    always @(posedge sys_clk) begin
        if (!sys_rst_n) begin
            state       <= IDLE;
            bit_cnt     <= 5'd0;
            sclk        <= 1'b1;
            clk_div_en  <= 1'b0;
            load        <= 1'b0;
            latch_rx    <= 1'b0;
            assert_cs   <= 1'b0;
            deassert_cs <= 1'b0;
            busy        <= 1'b0;
            done        <= 1'b0;
        end else begin
            // One-cycle pulses default low every cycle
            load        <= 1'b0;
            latch_rx    <= 1'b0;
            assert_cs   <= 1'b0;
            deassert_cs <= 1'b0;
            done        <= 1'b0;

            case (state)
                //--------------------------------------------------------------
                IDLE: begin
                    sclk       <= 1'b1;
                    clk_div_en <= 1'b0;
                    busy       <= 1'b0;
                    if (start && spi_en) begin
                        state      <= TRANSFER;
                        bit_cnt    <= 5'd0;     // cleared at start of each transfer
                        load       <= 1'b1;     // first cycle of TRANSFER only
                        assert_cs  <= 1'b1;     // first cycle of TRANSFER only
                        busy       <= 1'b1;
                        clk_div_en <= 1'b1;
                    end
                end

                //--------------------------------------------------------------
                TRANSFER: begin
                    busy       <= 1'b1;
                    clk_div_en <= 1'b1;

                    if (fall_en) begin
                        sclk <= 1'b0;
                    end

                    if (rise_en) begin
                        sclk    <= 1'b1;
                        bit_cnt <= bit_cnt + 5'd1;

                        if (bit_cnt == 5'd15) begin
                            // This is the 16th rising edge: counter becomes 16
                            state       <= DONE;
                            latch_rx    <= 1'b1;
                            deassert_cs <= 1'b1;
                            done        <= 1'b1;
                            clk_div_en  <= 1'b0;
                        end
                    end
                end

                //--------------------------------------------------------------
                DONE: begin
                    sclk       <= 1'b1;
                    clk_div_en <= 1'b0;
                    busy       <= 1'b0;     // low from the first IDLE cycle on
                    state      <= IDLE;
                end

                default: begin
                    state <= IDLE;
                end
            endcase
        end
    end

endmodule
