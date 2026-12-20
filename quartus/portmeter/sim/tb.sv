// SPDX-License-Identifier: GPL-3.0-or-later
`timescale 1ns/1ps
module tb;
    localparam integer HZ = 11;
    reg clk = 0;
    always #5 clk = ~clk;
    wire latch, c1, c2;
    top #(.HZ(HZ)) dut(.clk(clk), .pad_t12(1'b1), .pad_d6(1'b0), .bridge_h10(1'b1),
                      .pad_p14(latch), .pad_j13(c1), .pad_k16(c2));
    integer i;
    reg want_clk, want_latch;
    initial begin
        #1;
        for (i = 0; i < 64*HZ; i = i+1) begin
            want_clk = (i / (8*HZ)) % 4 != 3;
            want_latch = (i / (8*HZ)) % 4 == 1;
            if ({c1,c2,latch} !== {want_clk,want_clk,want_latch})
                $fatal(1, "unexpected outputs at tick %d", i);
            if (dut.stat[739:736] !== {~latch,latch,~c1,c1} ||
                dut.stat[3:0] !== 8-(i/HZ)%8)
                $fatal(1, "screen flags or countdown at tick %d", i);
            @(negedge clk);
        end
        $display("PASS two cycles of static CLOCK/LATCH, labels and countdown");
        $finish;
    end
endmodule
