`timescale 1ns / 1ps
module ClockDivider (
    input  wire clk_100mhz,
    output reg  clk_10mhz
);
    reg [2:0] count;
    initial begin
        count     = 0;
        clk_10mhz = 0;
    end
    // Toggle every 5 cycles ? period = 10 cycles = 10MHz
    always @(posedge clk_100mhz) begin
        if (count == 3'd4) begin
            count     <= 3'd0;
            clk_10mhz <= ~clk_10mhz;
        end else
            count <= count + 3'd1;
    end
endmodule