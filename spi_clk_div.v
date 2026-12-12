`timescale 1ns / 1ps
module spi_clk_div (
    input  wire       sys_clk,
    input  wire       sys_rst_n,
    input  wire [7:0] clk_div,
    input  wire       en,
    output reg        fall_en,
    output reg        rise_en
);

    reg [7:0] counter;
    reg       phase;

    // Counter has reached (or passed) the programmed half-period value
    wire wrap = (counter >= clk_div);

    always @(posedge sys_clk) begin
        if (!sys_rst_n) begin
            counter <= 8'd0;
            phase   <= 1'b0;
            fall_en <= 1'b0;
            rise_en <= 1'b0;
        end else if (!en) begin
            // Disabled: hold everything at zero, no pulses
            counter <= 8'd0;
            phase   <= 1'b0;
            fall_en <= 1'b0;
            rise_en <= 1'b0;
        end else begin
            // Pulses default low so they last exactly one sys_clk cycle
            fall_en <= 1'b0;
            rise_en <= 1'b0;

            if (wrap) begin
                counter <= 8'd0;
                phase   <= ~phase;
                fall_en <= ~phase;   // wrap while phase = 0 -> SCLK falling event
                rise_en <=  phase;   // wrap while phase = 1 -> SCLK rising event
            end else begin
                counter <= counter + 8'd1;
            end
        end
    end

endmodule