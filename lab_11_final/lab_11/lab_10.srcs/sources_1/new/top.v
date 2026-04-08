`timescale 1ns / 1ps
module top (
    input  wire clk,      // 100 MHz board clock (W5)
    input  wire btnC,     // center button = reset (U18)
    // input  wire [5:0] sw, // switches not needed

    output wire [5:0] led,       // LD5..LD0
    output wire [6:0] seg,       // seven-segment cathodes
    output wire [3:0] an         // seven-segment anodes
);

    wire clk_10mhz;
    wire [5:0] led_val;
    wire       led_we;

    // 1. Divide 100 MHz ? 10 MHz for the processor
    ClockDivider u_clkdiv (
        .clk_100mhz(clk),
        .clk_10mhz(clk_10mhz)
    );

    // 2. Single-cycle RISC-V processor
    TopLevelProcessor u_cpu (
        .clk(clk_10mhz),
        .reset(btnC),
        //.switch_in(sw), // switch input commented
        .led_out(led_val),
        .led_write_en(led_we)
    );

    // 3. Raw LEDs mirror the countdown value (binary)
    assign led = led_val;

    // 4. Seven-segment shows countdown in decimal
    sevenseg_basys3 u_seg (
        .sys_clk(clk),
        .sys_rst(btnC),
        .val_in({10'b0, led_val}),
        .seg(seg),
        .an(an)
    );

endmodule