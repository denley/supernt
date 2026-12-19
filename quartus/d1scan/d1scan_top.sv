// SPDX-License-Identifier: GPL-3.0-or-later
// Port 2 passive loopback detector, notes/portlink.md. At 74.25 MHz take
// samples ~5 us into LATCH and ~5 us after it falls, then all 32 pad bits.
// Classify normal/inverted loopbacks and ordinary controller patterns.
module d1scan (
    input wire clk, latch, pad_clk,
    input wire [28:0] cand,
    output wire [115:0] codes,
    output wire [28:0] matched
);
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *)
    reg [28:0] meta = 0, pins = 0;
    reg old_latch = 0, old_clk = 0;
    reg [8:0] delay_count = 0;
    reg [5:0] idx = 32;
    reg [28:0] during, after_latch, changed, id_ok, tail_ok, inv_id, inv_tail;
    reg evaluate = 0;
    always @(posedge clk) begin
        evaluate <= old_clk && !pad_clk && idx == 31;
        meta <= cand;
        pins <= meta;
        old_latch <= latch;
        old_clk <= pad_clk;
        if (old_latch != latch)
            delay_count <= 371;
        else if (delay_count != 0) begin
            delay_count <= delay_count - 1'b1;
            if (delay_count == 1) begin
                if (latch) during <= pins;
                else after_latch <= pins;
            end
        end
        if (latch) begin
            idx <= 0;
            changed <= 0;
            id_ok <= '1;
            tail_ok <= '1;
            inv_id <= '1;
            inv_tail <= '1;
        end else if (old_clk && !pad_clk && idx < 32) begin
            idx <= idx + 1'b1;
            changed <= changed | (pins ^ after_latch);
            if (idx >= 12 && idx < 16) id_ok <= id_ok & pins;
            if (idx >= 12 && idx < 16) inv_id <= inv_id & ~pins;
            if (idx >= 16) inv_tail <= inv_tail & pins;
            if (idx >= 16) tail_ok <= tail_ok & ~pins;
        end
    end

    // Evaluate after bit 31 one cycle after sampling. Never count the
    // extra (33rd) pulse as another poll.
    reg [28:0] prev = 0;
    reg [3:0] result [0:28];
    reg [3:0] count [0:28];
    genvar i;
    generate for (i=0; i<29; i=i+1) begin : classify
        initial begin count[i] = 0; result[i] = 0; end
        wire looped = !changed[i] && (during[i] != after_latch[i]);
        always @(posedge clk) begin
            if (evaluate) begin
                prev[i] <= during[i];
                if (!looped) count[i] <= 0;
                else if (prev[i] != during[i]) count[i] <= 1;
                else if (count[i] < 8) count[i] <= count[i] + 1'b1;
                result[i] <= looped ? (during[i] ? 4'hA : 4'hB) :
                             id_ok[i] && tail_ok[i] ? 4'hC :
                             inv_id[i] && inv_tail[i] ? 4'hD :
                             changed[i] ? 4'd2 : {3'd0, after_latch[i]};
            end
        end
        assign matched[i] = count[i] == 8;
        assign codes[4*i +: 4] = result[i];
    end endgenerate
endmodule

module top #(
    parameter integer START_US = 200000
) (
    input wire clk, pad_t12,
    input wire [28:0] cand,
    output wire pad_p14, pad_j13, pad_k16,
    output wire pclk,
    output reg s0, s1, s2,
    output reg [7:0] ch1, ch2, ch3
);
    wire [31:0] raw1, raw2, polls;
    wire latch_pad, clock_pad;
    pad_poll #(.START_US(START_US)) pads (
        .clk(clk), .fast(1'b0), .p14(latch_pad), .j13k16(clock_pad),
        .t12(pad_t12), .d6(cand[6]), .raw(raw1), .raw2(raw2),
        .is_std(), .is_std2(), .polls(polls));

    assign pad_p14 = latch_pad;
    assign pad_j13 = clock_pad;
    assign pad_k16 = clock_pad;
    wire [115:0] codes;
    wire [28:0] matched;
    d1scan scan (.clk(clk), .latch(latch_pad), .pad_clk(clock_pad),
                 .cand(cand), .codes(codes), .matched(matched));
    wire [767:0] stat = {3'd0, matched, 524'd0, codes, raw2, raw1, polls};
    wire [7:0] vr, vg, vb;
    wire vhs, vvs, vde;
    textmode #(.SCREEN_HEX("../../build/d1scan/screen.hex"),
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
