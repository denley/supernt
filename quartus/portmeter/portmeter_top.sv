// SPDX-License-Identifier: GPL-3.0-or-later
// Stretch one latch and one clock pulse so a DC meter can settle.
// Only the usual controller outputs change. Data pins stay inputs.
module top #(
    parameter integer HZ = 74250000
) (
    input wire clk, pad_t12, pad_d6, bridge_h10,
    output wire pad_p14, pad_j13, pad_k16,
    output wire pclk,
    output reg s0, s1, s2,
    output reg [7:0] ch1, ch2, ch3
);
    reg [$clog2(HZ)-1:0] tick = 0;
    reg [3:0] seconds = 8;
    reg clock_high = 1, latch_high = 0;
    reg next_latch = 1;
    always @(posedge clk) begin
        if (tick == HZ-1) begin
            tick <= 0;
            if (seconds == 1) begin
                seconds <= 8;
                // Idle, latch high, idle, clock low. One edge per phase.
                if (clock_high && !latch_high) begin
                    latch_high <= next_latch;
                    clock_high <= next_latch;
                    next_latch <= !next_latch;
                end else begin
                    latch_high <= 0;
                    clock_high <= 1;
                end
            end else seconds <= seconds - 1'b1;
        end else tick <= tick + 1'b1;
    end
    assign pad_p14 = latch_high;
    assign pad_j13 = clock_high;
    assign pad_k16 = clock_high;

    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *)
    reg [2:0] meta = 0, data = 0;
    always @(posedge clk) begin
        meta <= {bridge_h10, pad_d6, pad_t12};
        data <= meta;
    end
    wire [3:0] flags = {~latch_high, latch_high, ~clock_high, clock_high};
    wire [767:0] stat = {28'd0, flags, 608'd0, 31'd0, data[2], 31'd0, data[1],
                         31'd0, data[0], 28'd0, seconds};
    wire [7:0] vr, vg, vb;
    wire vhs, vvs, vde;
    textmode #(.SCREEN_HEX("../../build/portmeter/screen.hex"),
               .FONT_HEX("../../build/hwtest/font.hex")) txt (
        .clk(clk), .page(4'd0), .stat(stat), .rowstat(256'd0), .row_blank(1'b0),
        .row_next(), .r(vr), .g(vg), .b(vb), .hs(vhs), .vs(vvs), .de(vde),
        .frame_y(), .cx(), .cy(), .cell_row(), .cell_col(), .ext_q(8'h20), .fg());
    always @(posedge clk) begin
        {ch1, ch2, ch3} <= {vr, vg, vb};
        {s0, s1, s2}    <= {vvs, vde, vhs};
    end
    altddio_out #(
        .extend_oe_disable("OFF"), .intended_device_family("Cyclone V"),
        .invert_output("OFF"), .lpm_hint("UNUSED"), .lpm_type("altddio_out"),
        .oe_reg("UNREGISTERED"), .power_up_high("OFF"), .width(1)
    ) pclk_ddio (
        .datain_h(1'b0), .datain_l(1'b1), .outclock(clk), .dataout(pclk),
        .aclr(1'b0), .aset(1'b0), .oe(1'b1), .oe_out(), .outclocken(1'b1), .sclr(1'b0), .sset(1'b0)
    );
endmodule
