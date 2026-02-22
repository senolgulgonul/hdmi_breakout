// video_top.v - Breakout Game Top Level
// Tang Nano 9K - 1280x720 @ 60Hz
// S1 (pin 3)  = paddle left  (active low)
// S2 (pin 4)  = paddle right (active low) -- also acts as reset on power-up

module video_top
(
    input             I_clk        , // 27MHz - pin 52
    input             I_btn_left   , // S1 - pin 3  - active low
    input             I_btn_right  , // S2 - pin 4  - active low
    output     [3:0]  O_led        ,
    output            O_tmds_clk_p ,
    output            O_tmds_clk_n ,
    output     [2:0]  O_tmds_data_p,
    output     [2:0]  O_tmds_data_n
);

wire        tp0_vs_in  ;
wire        tp0_hs_in  ;
wire        tp0_de_in  ;
wire [ 7:0] tp0_data_r ;
wire [ 7:0] tp0_data_g ;
wire [ 7:0] tp0_data_b ;

reg         vs_r;
reg  [9:0]  cnt_vs;

wire serial_clk;
wire pll_lock;
wire hdmi4_rst_n;
wire pix_clk;
wire [1:0] game_state;

reg  [31:0] run_cnt;
wire        running;
wire        I_rst_n;

// Use AND of both buttons as reset (hold both to reset)
// or just use PLL lock as the only reset
assign I_rst_n = 1'b1; // always running, reset handled inside game

//--------------------------------------------------
// LED blink - shows board is alive
always @(posedge I_clk) begin
    if (run_cnt >= 32'd27_000_000) run_cnt <= 32'd0;
    else run_cnt <= run_cnt + 1'b1;
end

assign running  = (run_cnt < 32'd13_500_000) ? 1'b1 : 1'b0;
// LEDs: playing=blink, game_over=all on, win=all off
wire led_blink = (game_state == 2'd0) ? running   :
                 (game_state == 2'd1) ? 1'b0      : // game over: all LEDs on
                                        1'b1;       // win: all LEDs off
assign O_led[0] = led_blink;
assign O_led[1] = led_blink;
assign O_led[2] = led_blink;
assign O_led[3] = led_blink;

//--------------------------------------------------
// Framebuffer (game logic + video timing)
framebuffer framebuffer_inst
(
    .I_pxl_clk   (pix_clk      ),
    .I_rst_n     (hdmi4_rst_n  ),
    .I_btn_left  (I_btn_left   ),
    .I_btn_right (I_btn_right  ),
    .O_de         (tp0_de_in    ),
    .O_hs         (tp0_hs_in    ),
    .O_vs         (tp0_vs_in    ),
    .O_data_r     (tp0_data_r   ),
    .O_data_g     (tp0_data_g   ),
    .O_data_b     (tp0_data_b   ),
    .O_game_state (game_state   )
);

always @(posedge pix_clk) vs_r <= tp0_vs_in;

always @(posedge pix_clk or negedge hdmi4_rst_n) begin
    if (!hdmi4_rst_n) cnt_vs <= 10'd0;
    else if (vs_r && !tp0_vs_in) cnt_vs <= cnt_vs + 1'b1;
end

//--------------------------------------------------
// PLL + CLKDIV
Gowin_rPLL u_tmds_rpll
(.clkin  (I_clk     )
,.clkout (serial_clk)
,.lock   (pll_lock  )
);

assign hdmi4_rst_n = pll_lock;

CLKDIV u_clkdiv
(.RESETN(hdmi4_rst_n)
,.HCLKIN(serial_clk)
,.CLKOUT(pix_clk)
,.CALIB (1'b1)
);
defparam u_clkdiv.DIV_MODE = "5";
defparam u_clkdiv.GSREN    = "false";

//--------------------------------------------------
// DVI TX
DVI_TX_Top DVI_TX_Top_inst
(
    .I_rst_n       (hdmi4_rst_n  ),
    .I_serial_clk  (serial_clk   ),
    .I_rgb_clk     (pix_clk      ),
    .I_rgb_vs      (tp0_vs_in    ),
    .I_rgb_hs      (tp0_hs_in    ),
    .I_rgb_de      (tp0_de_in    ),
    .I_rgb_r       (tp0_data_r   ),
    .I_rgb_g       (tp0_data_g   ),
    .I_rgb_b       (tp0_data_b   ),
    .O_tmds_clk_p  (O_tmds_clk_p ),
    .O_tmds_clk_n  (O_tmds_clk_n ),
    .O_tmds_data_p (O_tmds_data_p),
    .O_tmds_data_n (O_tmds_data_n)
);

endmodule
