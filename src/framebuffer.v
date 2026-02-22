//==============================================================================
// framebuffer.v - Breakout Game
// Tang Nano 9K - 1280x720 @ 60Hz
// S1 (pin 3) = left, S2 (pin 4) = right, active low
//==============================================================================
module framebuffer
(
    input  wire        I_pxl_clk,
    input  wire        I_rst_n,
    input  wire        I_btn_left,
    input  wire        I_btn_right,
    output reg         O_de,
    output reg         O_hs,
    output reg         O_vs,
    output reg  [7:0]  O_data_r,
    output reg  [7:0]  O_data_g,
    output reg  [7:0]  O_data_b,
    output wire [1:0]  O_game_state
);

//==============================================================================
// Timing
//==============================================================================
parameter H_RES   = 1280;
parameter H_FP    = 110;
parameter H_SYNC  = 40;
parameter H_BP    = 220;
parameter H_TOTAL = 1650;
parameter V_RES   = 720;
parameter V_FP    = 5;
parameter V_SYNC  = 5;
parameter V_BP    = 20;
parameter V_TOTAL = 750;

//==============================================================================
// Brick pixel boundaries (precomputed: left=104, brick_w=100, gap=8, stride=108)
// Row boundaries (top=80, brick_h=24, gap=8, stride=32)
//==============================================================================
parameter C0S=104;  parameter C0E=204;
parameter C1S=212;  parameter C1E=312;
parameter C2S=320;  parameter C2E=420;
parameter C3S=428;  parameter C3E=528;
parameter C4S=536;  parameter C4E=636;
parameter C5S=644;  parameter C5E=744;
parameter C6S=752;  parameter C6E=852;
parameter C7S=860;  parameter C7E=960;
parameter C8S=968;  parameter C8E=1068;
parameter C9S=1076; parameter C9E=1176;
parameter R0S=80;   parameter R0E=104;
parameter R1S=112;  parameter R1E=136;
parameter R2S=144;  parameter R2E=168;

//==============================================================================
// Sync counters
//==============================================================================
reg [11:0] h_cnt, v_cnt;
wire de, O_vs_w;
reg  vs_prev;
wire vs_falling;

always @(posedge I_pxl_clk or negedge I_rst_n) begin
    if (!I_rst_n) h_cnt <= 12'd0;
    else if (h_cnt == H_TOTAL-1) h_cnt <= 12'd0;
    else h_cnt <= h_cnt + 12'd1;
end

always @(posedge I_pxl_clk or negedge I_rst_n) begin
    if (!I_rst_n) v_cnt <= 12'd0;
    else if (h_cnt == H_TOTAL-1) begin
        if (v_cnt == V_TOTAL-1) v_cnt <= 12'd0;
        else v_cnt <= v_cnt + 12'd1;
    end
end

assign de     = (h_cnt < H_RES) && (v_cnt < V_RES);
assign O_vs_w = ~((v_cnt >= V_RES+V_FP) && (v_cnt < V_RES+V_FP+V_SYNC));

always @(posedge I_pxl_clk) begin
    O_hs    <= ~((h_cnt >= H_RES+H_FP) && (h_cnt < H_RES+H_FP+H_SYNC));
    O_vs    <= O_vs_w;
    O_de    <= de;
    vs_prev <= O_vs_w;
end

assign vs_falling   = vs_prev & ~O_vs_w;
assign O_game_state = game_state;

//==============================================================================
// Button debounce
//==============================================================================
reg [15:0] deb_l, deb_r;
always @(posedge I_pxl_clk or negedge I_rst_n) begin
    if (!I_rst_n) begin deb_l <= 16'hFFFF; deb_r <= 16'hFFFF; end
    else begin
        deb_l <= {deb_l[14:0], I_btn_left};   // S1=left
        deb_r <= {deb_r[14:0], I_btn_right};  // S2=right
    end
end
wire btn_left  = (deb_r == 16'h0000);
wire btn_right = (deb_l == 16'h0000);

//==============================================================================
// Game registers - game logic writes these
//==============================================================================
reg [11:0] paddle_x;
reg [11:0] ball_x, ball_y;
reg        dir_x, dir_y;
reg [29:0] bricks;
reg [1:0]  game_state;
reg [6:0]  pause_cnt;

//==============================================================================
// Display registers - renderer reads these, stable per frame
//==============================================================================
reg [11:0] disp_paddle_x;
reg [11:0] disp_ball_x, disp_ball_y;
reg [29:0] disp_bricks;

//==============================================================================
// Brick hit detection (uses game registers)
//==============================================================================
wire [11:0] ball_cx = ball_x + 12'd8;
wire [11:0] ball_cy = ball_y + 12'd8;

wire bc0 = (ball_cx >= C0S) && (ball_cx < C0E);
wire bc1 = (ball_cx >= C1S) && (ball_cx < C1E);
wire bc2 = (ball_cx >= C2S) && (ball_cx < C2E);
wire bc3 = (ball_cx >= C3S) && (ball_cx < C3E);
wire bc4 = (ball_cx >= C4S) && (ball_cx < C4E);
wire bc5 = (ball_cx >= C5S) && (ball_cx < C5E);
wire bc6 = (ball_cx >= C6S) && (ball_cx < C6E);
wire bc7 = (ball_cx >= C7S) && (ball_cx < C7E);
wire bc8 = (ball_cx >= C8S) && (ball_cx < C8E);
wire bc9 = (ball_cx >= C9S) && (ball_cx < C9E);
wire br0 = (ball_cy >= R0S) && (ball_cy < R0E);
wire br1 = (ball_cy >= R1S) && (ball_cy < R1E);
wire br2 = (ball_cy >= R2S) && (ball_cy < R2E);

wire ball_in_col = bc0|bc1|bc2|bc3|bc4|bc5|bc6|bc7|bc8|bc9;
wire ball_in_row = br0|br1|br2;

wire [3:0] ball_col_idx = bc0?4'd0: bc1?4'd1: bc2?4'd2: bc3?4'd3: bc4?4'd4:
                          bc5?4'd5: bc6?4'd6: bc7?4'd7: bc8?4'd8: bc9?4'd9: 4'd15;
wire [1:0] ball_row_idx = br0?2'd0: br1?2'd1: br2?2'd2: 2'd3;
wire [5:0] ball_row_off = (ball_row_idx==2'd0)?6'd0:(ball_row_idx==2'd1)?6'd10:6'd20;
wire [5:0] ball_brick_idx = ball_row_off + {2'd0, ball_col_idx};
wire ball_hits_brick = ball_in_col && ball_in_row && bricks[ball_brick_idx];

//==============================================================================
// Game logic - runs at 60Hz on VS falling edge
//==============================================================================
always @(posedge I_pxl_clk or negedge I_rst_n) begin
    if (!I_rst_n) begin
        paddle_x      <= 12'd592;
        ball_x        <= 12'd632;
        ball_y        <= 12'd640;
        dir_x         <= 1'b0;
        dir_y         <= 1'b1;
        bricks        <= 30'h3FFFFFFF;
        game_state    <= 2'd0;
        pause_cnt     <= 7'd0;
        disp_paddle_x <= 12'd592;
        disp_ball_x   <= 12'd632;
        disp_ball_y   <= 12'd640;
        disp_bricks   <= 30'h3FFFFFFF;
    end else if (vs_falling) begin

        // Snapshot BEFORE update - stable display for upcoming frame
        if (game_state == 2'd0) begin
            disp_paddle_x <= paddle_x;
            disp_ball_x   <= ball_x;
            disp_ball_y   <= ball_y;
            disp_bricks   <= bricks;
        end

        case (game_state)

        2'd0: begin // PLAYING
            // Paddle
            if (btn_left && paddle_x >= 12'd4)
                paddle_x <= paddle_x - 12'd4;
            if (btn_right && paddle_x <= 12'd1184)
                paddle_x <= paddle_x + 12'd4;

            // Ball X
            if (!dir_x) begin
                if (ball_x >= 12'd1262) begin
                    dir_x <= 1'b1; ball_x <= 12'd1262;
                end else
                    ball_x <= ball_x + 12'd2;
            end else begin
                if (ball_x <= 12'd2) begin
                    dir_x <= 1'b0; ball_x <= 12'd2;
                end else
                    ball_x <= ball_x - 12'd2;
            end

            // Ball Y
            if (!dir_y) begin // moving down
                if ((ball_y >= 12'd642) &&
                    (ball_x + 12'd16 > paddle_x) &&
                    (ball_x < paddle_x + 12'd96)) begin
                    dir_y <= 1'b1; ball_y <= 12'd642;
                end else if (ball_hits_brick) begin
                    bricks[ball_brick_idx] <= 1'b0;
                    dir_y <= 1'b1; ball_y <= ball_y - 12'd2;
                end else if (ball_y >= 12'd704) begin
                    game_state <= 2'd1; pause_cnt <= 7'd0;
                end else
                    ball_y <= ball_y + 12'd2;
            end else begin // moving up
                if (ball_y <= 12'd2) begin
                    dir_y <= 1'b0; ball_y <= 12'd2;
                end else if (ball_hits_brick) begin
                    bricks[ball_brick_idx] <= 1'b0;
                    dir_y <= 1'b0; ball_y <= ball_y + 12'd2;
                end else
                    ball_y <= ball_y - 12'd2;
            end

            // Win
            if (bricks == 30'h0) begin
                game_state <= 2'd2; pause_cnt <= 7'd0;
            end
        end

        2'd1: begin // GAME OVER - 2s pause then reset
            disp_ball_x   <= 12'd2000;
            disp_ball_y   <= 12'd2000;
            disp_paddle_x <= paddle_x;
            disp_bricks   <= bricks;
            if (pause_cnt >= 7'd119) begin
                paddle_x   <= 12'd592; ball_x <= 12'd632; ball_y <= 12'd640;
                dir_x <= 1'b0; dir_y <= 1'b1; bricks <= 30'h3FFFFFFF;
                game_state <= 2'd0; pause_cnt <= 7'd0;
            end else
                pause_cnt <= pause_cnt + 7'd1;
        end

        2'd2: begin // WIN - 2s pause then reset
            disp_ball_x   <= 12'd2000;
            disp_ball_y   <= 12'd2000;
            disp_paddle_x <= paddle_x;
            disp_bricks   <= 30'h0;
            if (pause_cnt >= 7'd119) begin
                paddle_x   <= 12'd592; ball_x <= 12'd632; ball_y <= 12'd640;
                dir_x <= 1'b0; dir_y <= 1'b1; bricks <= 30'h3FFFFFFF;
                game_state <= 2'd0; pause_cnt <= 7'd0;
            end else
                pause_cnt <= pause_cnt + 7'd1;
        end

        default: game_state <= 2'd0;
        endcase
    end
end

//==============================================================================
// Pixel rendering - uses disp_* registers only
//==============================================================================

// Paddle
wire in_paddle = (h_cnt >= disp_paddle_x) && (h_cnt < disp_paddle_x + 12'd96) &&
                 (v_cnt >= 12'd660) && (v_cnt < 12'd672);

// Ball
wire in_ball = (h_cnt >= disp_ball_x) && (h_cnt < disp_ball_x + 12'd16) &&
               (v_cnt >= disp_ball_y) && (v_cnt < disp_ball_y + 12'd16);

// Bricks - explicit 30-way OR, no dynamic index
wire pc0 = (h_cnt >= C0S) && (h_cnt < C0E);
wire pc1 = (h_cnt >= C1S) && (h_cnt < C1E);
wire pc2 = (h_cnt >= C2S) && (h_cnt < C2E);
wire pc3 = (h_cnt >= C3S) && (h_cnt < C3E);
wire pc4 = (h_cnt >= C4S) && (h_cnt < C4E);
wire pc5 = (h_cnt >= C5S) && (h_cnt < C5E);
wire pc6 = (h_cnt >= C6S) && (h_cnt < C6E);
wire pc7 = (h_cnt >= C7S) && (h_cnt < C7E);
wire pc8 = (h_cnt >= C8S) && (h_cnt < C8E);
wire pc9 = (h_cnt >= C9S) && (h_cnt < C9E);
wire pr0 = (v_cnt >= R0S) && (v_cnt < R0E);
wire pr1 = (v_cnt >= R1S) && (v_cnt < R1E);
wire pr2 = (v_cnt >= R2S) && (v_cnt < R2E);

wire in_brick =
    (pr0&&pc0&&disp_bricks[0])  || (pr0&&pc1&&disp_bricks[1])  ||
    (pr0&&pc2&&disp_bricks[2])  || (pr0&&pc3&&disp_bricks[3])  ||
    (pr0&&pc4&&disp_bricks[4])  || (pr0&&pc5&&disp_bricks[5])  ||
    (pr0&&pc6&&disp_bricks[6])  || (pr0&&pc7&&disp_bricks[7])  ||
    (pr0&&pc8&&disp_bricks[8])  || (pr0&&pc9&&disp_bricks[9])  ||
    (pr1&&pc0&&disp_bricks[10]) || (pr1&&pc1&&disp_bricks[11]) ||
    (pr1&&pc2&&disp_bricks[12]) || (pr1&&pc3&&disp_bricks[13]) ||
    (pr1&&pc4&&disp_bricks[14]) || (pr1&&pc5&&disp_bricks[15]) ||
    (pr1&&pc6&&disp_bricks[16]) || (pr1&&pc7&&disp_bricks[17]) ||
    (pr1&&pc8&&disp_bricks[18]) || (pr1&&pc9&&disp_bricks[19]) ||
    (pr2&&pc0&&disp_bricks[20]) || (pr2&&pc1&&disp_bricks[21]) ||
    (pr2&&pc2&&disp_bricks[22]) || (pr2&&pc3&&disp_bricks[23]) ||
    (pr2&&pc4&&disp_bricks[24]) || (pr2&&pc5&&disp_bricks[25]) ||
    (pr2&&pc6&&disp_bricks[26]) || (pr2&&pc7&&disp_bricks[27]) ||
    (pr2&&pc8&&disp_bricks[28]) || (pr2&&pc9&&disp_bricks[29]);

wire is_black = in_paddle | in_ball | in_brick;

always @(posedge I_pxl_clk) begin
    if (de) begin
        if (is_black) begin
            O_data_r <= 8'd0;   O_data_g <= 8'd0;   O_data_b <= 8'd0;
        end else begin
            O_data_r <= 8'd255; O_data_g <= 8'd255; O_data_b <= 8'd0;
        end
    end else begin
        O_data_r <= 8'd0; O_data_g <= 8'd0; O_data_b <= 8'd0;
    end
end

endmodule
