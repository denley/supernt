// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
module tb;
    reg clk = 0;
    always #6.734 clk = ~clk;
    wire latch, pad_clk;
    wire [31:0] polls;
    reg [15:0] pad;
    reg [28:0] normal = 0, inverted = 0;
    wire [28:0] cand;
    wire [115:0] codes;
    wire [28:0] matched;

    pad_poll #(.START_US(10)) pads (
        .clk(clk), .fast(1'b0), .p14(latch), .j13k16(pad_clk), .t12(1'b1),
        .d6(cand[6]), .raw(), .is_std(), .raw2(), .is_std2(), .polls(polls));
    d1scan scan (.clk(clk), .latch(latch), .pad_clk(pad_clk), .cand(cand),
                 .codes(codes), .matched(matched));

    always @(posedge latch or posedge pad_clk)
        if (latch) pad <= ~16'h0123;
        else pad <= pad >> 1;
    // A delayed resistor loop, two pads, static high and low and a false
    // loopback that looks good up to the last bit of a poll.
    wire [28:0] idle = {24'hffffff, latch || (scan.idx == 31),
                        pad[0], ~pad[0], 1'b0, 1'b1};
    assign #1200 cand = (idle & ~(normal | inverted)) |
                        (latch ? normal : inverted);

    task automatic check(input [28:0] want);
        begin
            @(posedge polls[0] or negedge polls[0]);
            @(negedge clk);
            if (matched !== want || codes[19:0] !== 20'h2cd01)
                $fatal(1, "poll %d mask %h expected %h states %h", polls, matched, want, codes);
            // Skip the quiet interval only. Keep all 33 stock pulses.
            pads.wait_c = 10;
        end
    endtask
    initial begin
        check(0);
        normal = 1 << 6; // D0 positive control
        repeat(7) check(0);
        check(normal);
        if (codes[27:24] !== 4'hA) $fatal(1, "D6 polarity");
        normal = 1 << 28;
        inverted = 1 << 6;
        repeat(7) check(0);
        check(normal | inverted);
        if (codes[27:24] !== 4'hB || codes[115:112] !== 4'hA)
            $fatal(1, "polarity or pin order");
        check(normal | inverted);
        normal = 0;
        inverted = 0;
        check(0);
        $display("PASS D1 scan, D6 control, both polarities, pads, noise and disconnect");
        $finish;
    end
    initial #20000000 $fatal(1, "timeout");
endmodule
