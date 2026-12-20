// SPDX-License-Identifier: GPL-3.0-or-later
// Port 2 bridge test. The long LATCH pulse after each stock poll frames
// the transfer on D1. D0 stays connected to player 2 throughout.
// Never use the fast poll interval with this timing.
module portlink (
    input wire clk, d1, start,
    input wire [31:0] tx,
    output wire busy, clock_high,
    output wire [31:0] rx,
    output wire done
);
    // 74.25 MHz. Allow 48 us for sync, then 32 x 16 us MSB first.
    // Low for 4 us = 1, low for 12 us = 0. Read D1 at 8 us.
    localparam integer T = 297; // 4 us
    reg [11:0] tick = 0;
    reg [5:0] left = 0;
    reg [31:0] send_word = 0, received = 0;
    reg high = 1;
    (* altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION FORCED_IF_ASYNCHRONOUS" *)
    reg [1:0] sync = 2'b11;
    assign busy = left != 0;
    assign clock_high = high;
    assign rx = received;
    assign done = left == 1 && tick == 0;
    always @(posedge clk) begin
        sync <= {sync[0], d1};
        if (!busy) begin
            if (start) begin
                left <= 33;
                tick <= 12*T-1;
                send_word <= tx;
            end
        end else if (tick == 0) begin
            left <= left - 1'b1;
            tick <= 4*T-1;
            high <= left == 1;
        end else begin
            tick <= tick - 1'b1;
            if (left <= 32) begin
                if (tick == 3*T && send_word[31]) high <= 1;
                if (tick == 2*T) received <= {received[30:0], sync[1]};
                if (tick == T) begin
                    high <= 1;
                    send_word <= {send_word[30:0], 1'b0};
                end
            end
        end
    end
endmodule

module top #(
    parameter integer START_US = 200000
) (
    input wire clk, pad_t12, pad_d6, bridge_h10,
    output wire pad_p14, pad_j13, pad_k16,
    output wire pclk,
    output reg s0, s1, s2,
    output reg [7:0] ch1, ch2, ch3
);
    wire [31:0] raw1, raw2, polls;
    wire std1, std2, latch_pad, clock_pad;
    pad_poll #(.START_US(START_US)) pads (
        .clk(clk), .fast(1'b0), .p14(latch_pad), .j13k16(clock_pad),
        .t12(pad_t12), .d6(pad_d6), .raw(raw1), .raw2(raw2),
        .is_std(std1), .is_std2(std2), .polls(polls));

    reg prev = 0;
    reg [31:0] last = 0, good = 0;
    reg [15:0] token = 0;
    wire busy, clock_high, done;
    wire [31:0] rx;
    wire [31:0] tx = {8'hA5, token, 8'h5A ^ token[15:8] ^ token[7:0]};
    portlink link (.clk(clk), .d1(bridge_h10), .start(prev != polls[0]), .tx(tx),
                   .busy(busy), .clock_high(clock_high), .rx(rx), .done(done));
    assign pad_p14 = latch_pad | busy;
    assign pad_j13 = busy ? clock_high : clock_pad;
    assign pad_k16 = pad_j13;
    always @(posedge clk) begin
        prev <= polls[0];
        if (done) begin
            last <= rx;
            if (rx[31:16] == ~rx[15:0] && rx[31:16] != 0) begin
                token <= rx[31:16];
                good <= good + 1'b1;
            end else token <= 0;
        end
    end

    wire [767:0] stat = {29'd0, token != 0, std2, std1, 544'd0,
                         tx, good, last, raw2, raw1, polls};
    wire [7:0] vr, vg, vb;
    wire vhs, vvs, vde;
    textmode #(.SCREEN_HEX("../../build/portlink/screen.hex"),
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
