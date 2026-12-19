// SPDX-License-Identifier: GPL-3.0-or-later
// Two shift registers and a LATCH-controlled multiplexer at the physical pins.
`timescale 1ns/1ps
module tb;
    reg clk = 0, pico = 0;
    always #6.734 clk = ~clk;
    wire latch, c1, c2;
    reg [15:0] p1, p2;
    always @(posedge latch or posedge c1)
        if (latch) p1 <= ~16'h0001;
        else p1 <= p1 >> 1;
    always @(posedge latch or posedge c2)
        if (latch) p2 <= ~16'h0100;
        else p2 <= p2 >> 1;
    wire d6;
    assign #150 d6 = latch ? pico : p2[0];
    top #(.START_US(100)) dut(.clk(clk), .pad_t12(p1[0]), .pad_d6(d6),
                              .pad_p14(latch), .pad_j13(c1), .pad_k16(c2));

    // Read CLOCK at the Pico's sample time. Return data with a 1 us delay.
    task automatic transfer(input [31:0] req, input [31:0] expected);
        integer i;
        reg [31:0] reply;
        begin
            @(posedge latch);
            #16000;
            if (latch) $fatal(1, "missing short pad latch");
            @(posedge latch);
            #16000;
            if (!latch) $fatal(1, "missing long link latch");
            if (dut.raw1 !== 32'hffff0001 || dut.raw2 !== 32'hffff0100)
                $fatal(1, "pad data %h %h", dut.raw1, dut.raw2);
            for (i=31; i>=0; i=i-1) begin
                @(negedge c2);
                #1000 pico = req[i];
                #7250 reply[i] = c2;
                if (!latch) $fatal(1, "short link frame");
            end
            @(negedge latch);
            #1000;
            if (reply !== expected || dut.last !== req)
                $fatal(1, "tx %h want %h rx %h want %h", reply, expected, dut.last, req);
            $display("request %h reply %h", req, reply);
        end
    endtask

    initial begin
        transfer(32'h1234edcb, 32'ha500005a);
        transfer(32'h1234edca, 32'ha512347c);  // broken complement
        transfer(32'hffffffff, 32'ha500005a);  // unplugged
        transfer(32'h80017ffe, 32'ha500005a);
        transfer(32'h00000000, 32'ha58001db);
        if (dut.good !== 2 || dut.polls !== 5) $fatal(1, "bad counters");
        $display("PASS two pads, valid, corrupt and absent bridge");
        $finish;
    end
    initial #80000000 $fatal(1, "timeout");
endmodule
