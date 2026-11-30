`timescale 1ns / 1ps
`include "jtframe_defines.vh"

module cps_gamebub_top (
  input  logic               clock,
  input  logic               reset,
  input  logic               clocks_clockIn50M,
  output logic               clocks_clockOutSystem,
  output logic               clocks_clockOutDisplay,
  output logic               clocks_clockOutSpi,
  output logic               clocks_locked,
  output logic        [3:0]  video_data_r,
  output logic        [3:0]  video_data_g,
  output logic        [3:0]  video_data_b,
  output logic               video_dataEnable,
  output logic               video_vblank,
  output logic               video_hblank,
  input  logic               host_mem_enable,
  input  logic               host_mem_write,
  output logic               host_mem_done,
  input  logic        [31:0] host_mem_address,
  output logic        [31:0] host_mem_dataRead,
  input  logic        [31:0] host_mem_dataWrite,
  input  logic               host_commandHost_request,
  output logic               host_commandHost_busy,
  output logic               host_commandHost_done,
  output logic               host_commandHost_error,
  output logic               host_commandCore_request,
  input  logic               host_commandCore_busy,
  input  logic               host_commandCore_done,
  input  logic               host_commandCore_error,
  output logic signed [15:0] audio_left,
  output logic signed [15:0] audio_right,
  input  logic               input_buttons_a,
  input  logic               input_buttons_b,
  input  logic               input_buttons_x,
  input  logic               input_buttons_y,
  input  logic               input_buttons_up,
  input  logic               input_buttons_down,
  input  logic               input_buttons_left,
  input  logic               input_buttons_right,
  input  logic               input_buttons_l,
  input  logic               input_buttons_r,
  input  logic               input_buttons_start,
  input  logic               input_buttons_select,
  output logic               sdram_clock,
  output logic        [1:0]  sdram_cke,
  output logic        [1:0]  sdram_cs,
  output logic               sdram_ras,
  output logic               sdram_cas,
  output logic               sdram_we,
  output logic        [1:0]  sdram_dqm,
  output logic        [1:0]  sdram_bank,
  output logic        [12:0] sdram_address,
  input  logic        [15:0] sdram_dataIn,
  output logic        [15:0] sdram_dataOut,
  output logic               sdram_dataDir,
  output logic               sram_ceN,
  output logic               sram_weN,
  output logic               sram_oeN,
  output logic        [1:0]  sram_writeMaskN,
  output logic        [17:0] sram_address,
  input  logic        [15:0] sram_dataIn,
  output logic        [15:0] sram_dataOut,
  output logic               sram_dataDir
);

  wire clk_fb, clk_96_raw, clk_48_raw, clk_33_raw, clk_192_raw, clk_24_raw, clk_sdram_raw;
  wire pll_locked;

  MMCME2_BASE #(
    .BANDWIDTH("OPTIMIZED"),
    .CLKFBOUT_MULT_F(19.250),
    .CLKIN1_PERIOD(20.0),
    .CLKOUT0_DIVIDE_F(10.0),
    .CLKOUT1_DIVIDE(20),
    .CLKOUT2_DIVIDE(29),
    .CLKOUT3_DIVIDE(5),
    .CLKOUT4_DIVIDE(40),
    .CLKOUT5_DIVIDE(10),
    .CLKOUT5_PHASE(-90.0),
    .DIVCLK_DIVIDE(1)
  ) u_mmcm (
    .CLKOUT0(clk_96_raw),
    .CLKOUT1(clk_48_raw),
    .CLKOUT2(clk_33_raw),
    .CLKOUT3(clk_192_raw),
    .CLKOUT4(clk_24_raw),
    .CLKOUT5(clk_sdram_raw),
    .CLKFBOUT(clk_fb),
    .LOCKED(pll_locked),
    .CLKIN1(clocks_clockIn50M),
    .PWRDWN(1'b0),
    .RST(1'b0),
    .CLKFBIN(clk_fb)
  );

  wire clk96, clk48, clk24;
  BUFG bufg_96  (.I(clk_96_raw),  .O(clk96));
  BUFG bufg_48  (.I(clk_48_raw),  .O(clk48));
  BUFG bufg_dpi (.I(clk_33_raw),  .O(clocks_clockOutDisplay));
  BUFG bufg_spi (.I(clk_192_raw), .O(clocks_clockOutSpi));
  BUFG bufg_24  (.I(clk_24_raw),  .O(clk24));

  assign clocks_clockOutSystem = clk48;
  assign clocks_locked = pll_locked;

  BUFG bufg_sdram    (.I(clk_sdram_raw), .O(sdram_clock));

  reg [3:0] rst96_sr = 4'hF, rst48_sr = 4'hF, rst24_sr = 4'hF;
  always @(posedge clk96) rst96_sr <= {rst96_sr[2:0], reset | ~pll_locked};
  always @(posedge clk48) rst48_sr <= {rst48_sr[2:0], reset | ~pll_locked};
  always @(posedge clk24) rst24_sr <= {rst24_sr[2:0], reset | ~pll_locked};
  wire rst96 = rst96_sr[3];
  wire rst48 = rst48_sr[3];
  wire rst24 = rst24_sr[3];
  reg        core_running = 1'b0;
  reg [31:0] dipsw_reg    = 32'hFFFF_FFFF;
  reg [31:0] status_reg   = 32'h0;
  reg [25:0] ioctl_addr_r = 26'd0;
  reg [7:0]  ioctl_dout_r = 8'd0;
  reg        ioctl_rom_r  = 1'b0;
  reg        mem_done_r   = 1'b0;
  reg [31:0] mem_rdata_r  = 32'd0;

  reg        wr_toggle_48 = 1'b0;
  reg [2:0]  wr_sync_96   = 3'b0;
  wire       wr_start_96  = wr_sync_96[2] ^ wr_sync_96[1];
  reg        ioctl_wr_96  = 1'b0;
  reg        wr_busy_96   = 1'b0;
  reg        ack_toggle_96= 1'b0;
  reg [2:0]  ack_sync_48  = 3'b0;
  wire       ack_pulse_48 = ack_sync_48[2] ^ ack_sync_48[1];

  // Game Bub HostV0 官方规范：2=StatusSetup, 3=StatusCoreHalt, 4=StatusCoreRun
  reg [2:0]  host_status_r   = 3'd2;
  reg [31:0] cmd_mem [0:15]; // 0xF000_0000 ~ 0xF000_003C 命令参数与结果寄存器组
  reg [31:0] user_reg_0      = 32'd0;
  reg [31:0] user_reg_2000   = 32'd0;

  // CommandChannel 标准 request -> busy -> done 握手状态机
  reg [1:0]  cmd_state       = 2'd0; // 0=IDLE, 1=BUSY, 2=DONE
  reg        cmd_busy_r      = 1'b0;
  reg        cmd_done_r      = 1'b0;
  reg        cmd_err_r       = 1'b0;
  integer    ci;

  // 32-bit Word -> 4x 8-bit Byte 拆包状态机
  reg [3:0]  unpack_step     = 4'd0;
  reg        unpack_waiting  = 1'b0;
  reg [25:0] unpack_addr     = 26'd0;
  reg [31:0] unpack_data     = 32'd0;

  always @(posedge clk48) begin
    if (rst48) begin
      core_running    <= 1'b0;
      host_status_r   <= 3'd2; // StatusSetup
      ioctl_rom_r     <= 1'b0;
      mem_done_r      <= 1'b0;
      cmd_state       <= 2'd0;
      cmd_busy_r      <= 1'b0;
      cmd_done_r      <= 1'b0;
      cmd_err_r       <= 1'b0;
      unpack_step     <= 4'd0;
        unpack_waiting  <= 1'b0;
        ack_sync_48     <= 3'b0;
      user_reg_0      <= 32'd0;
      user_reg_2000   <= 32'd0;
      for (ci = 0; ci < 16; ci = ci + 1) cmd_mem[ci] <= 32'd0;
    end else begin
      mem_done_r <= 1'b0;
        ack_sync_48 <= {ack_sync_48[1:0], ack_toggle_96};

      // 1. 32-bit ROM 字拆成 4 个连续字节写入 jtcps1
      if (unpack_step != 4'd0) begin
        if (ack_pulse_48) begin
          unpack_waiting <= 1'b0;
          mem_done_r     <= 1'b1;
          unpack_step    <= 4'd0;
        end
      end else if (host_mem_enable && !mem_done_r) begin
        if (host_mem_write) begin
          if (host_mem_address[31:28] == 4'h1) begin
            // 0x1000_0000: ROM 数据突发写入
            ioctl_rom_r    <= 1'b1;
            unpack_addr    <= host_mem_address[25:0];
            unpack_data    <= host_mem_dataWrite;
            wr_toggle_48   <= ~wr_toggle_48;
            unpack_waiting <= 1'b1;
            unpack_step    <= 4'd1;
          end else if (host_mem_address[31:12] == 20'hF0000) begin
            // 0xF000_0000: Host -> Core 命令与参数区
            mem_done_r <= 1'b1;
            cmd_mem[host_mem_address[5:2]] <= host_mem_dataWrite;
          end else begin
            // 0x0000_0000 / 0x0000_2000: settings.json 菜单设置寄存器
            mem_done_r <= 1'b1;
            if (host_mem_address[15:0] == 16'h0000) begin
              user_reg_0 <= host_mem_dataWrite;
              status_reg <= host_mem_dataWrite;
            end else if (host_mem_address[15:0] == 16'h2000) begin
              user_reg_2000 <= host_mem_dataWrite;
              if (host_mem_dataWrite[0]) begin
                core_running <= 1'b0;
              end
            end else if (host_mem_address[7:0] == 8'h08) begin
              dipsw_reg <= host_mem_dataWrite;
            end else if (host_mem_address[7:0] == 8'h0C) begin
              status_reg <= host_mem_dataWrite;
            end
          end
        end else begin
          // 读操作
          mem_done_r <= 1'b1;
          if (host_mem_address[31:12] == 20'hF0000) begin
            mem_rdata_r <= cmd_mem[host_mem_address[5:2]];
          end else if (host_mem_address[15:0] == 16'h0000) begin
            mem_rdata_r <= user_reg_0;
          end else if (host_mem_address[15:0] == 16'h2000) begin
            mem_rdata_r <= user_reg_2000;
          end else begin
            mem_rdata_r <= {29'd0, host_status_r};
          end
        end
      end

      // 2. Host -> Core 命令通道状态机 (严格遵循官方 Opcode 与 0xF000_0000 返回值)
      case (cmd_state)
        2'd0: begin // IDLE
          cmd_busy_r <= 1'b0;
          cmd_done_r <= 1'b0;
          cmd_err_r  <= 1'b0;
          if (host_commandHost_request) begin
            cmd_busy_r <= 1'b1;
            cmd_state  <= 2'd1;
          end
        end
        2'd1: begin // BUSY: 执行 0xF000_0000 中的命令并将结果写回 0xF000_0000
          case (cmd_mem[0][15:0])
            16'h0000: begin // GetStatus: 返回当前状态到 0xF000_0000
              cmd_mem[0] <= {29'd0, host_status_r};
            end
            16'h0100: begin // CoreRun: 解除核心复位并进入 StatusCoreRun(4)
              ioctl_rom_r   <= 1'b0;
              core_running  <= 1'b1;
              host_status_r <= 3'd4;
            end
            16'h0101: begin // CoreHalt: 暂停核心并进入 StatusCoreHalt(3)
              core_running  <= 1'b0;
              host_status_r <= 3'd3;
            end
            16'h0102: begin // SetupComplete: 设置完成，进入 StatusCoreHalt(3)
              ioctl_rom_r   <= 1'b0;
              core_running  <= 1'b0;
              host_status_r <= 3'd3;
            end
            16'h0200: begin // NotifyFocus
              // 保持当前状态
            end
            16'h0300: begin // FileWriteStart: 进入 ROM 下载模式
              ioctl_rom_r <= 1'b1;
            end
            16'h0301: begin // FileWriteEnd: 结束 ROM 下载模式
              ioctl_rom_r <= 1'b0;
            end
            16'h0302: begin // FileReadStart
              cmd_mem[0] <= 32'd0;
            end
            16'h0303: begin // FileReadEnd
            end
            default: begin
            end
          endcase
          cmd_busy_r <= 1'b0;
          cmd_done_r <= 1'b1;
          cmd_state  <= 2'd2;
        end
        2'd2: begin // DONE: 保持 done 为高直到 Host 撤销 request
          if (!host_commandHost_request) begin
            cmd_done_r <= 1'b0;
            cmd_state  <= 2'd0;
          end
        end
        default: cmd_state <= 2'd0;
      endcase
    end
  end

  always @(posedge clk96) begin
    wr_sync_96 <= {wr_sync_96[1:0], wr_toggle_48};
  end

  assign host_mem_done            = mem_done_r;
  assign host_mem_dataRead        = mem_rdata_r;
  assign host_commandHost_busy    = cmd_busy_r;
  assign host_commandHost_done    = cmd_done_r;
  assign host_commandHost_error   = cmd_err_r;
  assign host_commandCore_request = 1'b0;

  assign sram_ceN        = 1'b1;
  assign sram_weN        = 1'b1;
  assign sram_oeN        = 1'b1;
  assign sram_writeMaskN = 2'b11;
  assign sram_address    = 18'd0;
  assign sram_dataOut    = 16'd0;
  assign sram_dataDir    = 1'b0;

  reg  [3:0]  cen_cnt = 4'd0;
  always @(posedge clk96) begin
    if (rst96) cen_cnt <= 4'd0;
    else cen_cnt <= (cen_cnt == 4'd11) ? 4'd0 : cen_cnt + 4'd1;
  end
  wire        pxl2_cen = (cen_cnt == 4'd5) || (cen_cnt == 4'd11);
  wire        pxl_cen  = (cen_cnt == 4'd11);
  wire [7:0]  cps_r, cps_g, cps_b;
  wire        LHBL, LVBL, HS, VS;
  wire        dwnld_busy;

  wire [22:0] ba0_addr, ba1_addr, ba2_addr, ba3_addr;
  wire [3:0]  ba_rd, ba_wr;
  wire [3:0]  ba_dst, ba_dok, ba_rdy, ba_ack;
  wire [15:0] ba0_din, ba1_din, ba2_din, ba3_din;
  wire [1:0]  ba0_dsn, ba1_dsn, ba2_dsn, ba3_dsn;
  wire [15:0] prog_data;
  wire        prog_rdy, prog_ack, prog_dst, prog_dok;
  wire [1:0]  prog_ba;
  wire        prog_we, prog_rd;
  wire [1:0]  prog_mask;
  wire [22:0] prog_addr;
  wire [15:0] sdram_rdata;

  wire [9:0] joy1_cps = {
    input_buttons_r, input_buttons_l, input_buttons_b,
    input_buttons_x, input_buttons_y, input_buttons_a,
    input_buttons_up, input_buttons_down, input_buttons_left, input_buttons_right
  };

  wire sdram_init;
  wire core_rst = rst96 | sdram_init | ~core_running | dwnld_busy;

  jtcps2_game u_cps1 (
    .rst(core_rst), .clk(clk96), .rst24(rst24), .clk24(clk24),
    .rst48(rst48), .clk48(clk48), .rst96(rst96), .clk96(clk96),
    .pxl2_cen(pxl2_cen), .pxl_cen(pxl_cen),
    .red(cps_r), .green(cps_g), .blue(cps_b),
    .LHBL(LHBL), .LVBL(LVBL), .HS(HS), .VS(VS),
    .cab_1p({3'b111, ~input_buttons_start}),
    .coin({3'b111, ~input_buttons_select}),
    .joystick1(~joy1_cps), .joystick2(10'h3FF), .joystick3(10'h3FF), .joystick4(10'h3FF),
    .dial_x(2'b00), .dial_y(2'b00),
    .joyana_l1(16'd0), .joyana_l2(16'd0), .joyana_l3(16'd0), .joyana_l4(16'd0),
    .joyana_r1(16'd0), .joyana_r2(16'd0), .joyana_r3(16'd0), .joyana_r4(16'd0),
    .snd_en(6'h3F), .snd_vol(8'hFF),
    .status(status_reg), .dipsw(dipsw_reg),
    .dip_pause(1'b1), .dip_test(1'b1), .service(1'b1), .tilt(1'b1),
    .dip_flip(), .dip_fxlevel(2'b10), .gfx_en(4'hF), .debug_bus(8'd0), .debug_view(),
    .ioctl_addr(ioctl_addr_r), .ioctl_dout(ioctl_dout_r),
    .ioctl_wr(ioctl_wr_96), .ioctl_rom(ioctl_rom_r), .ioctl_ram(1'b0),
    .dwnld_busy(dwnld_busy), .data_read(sdram_rdata), .ioctl_cart(1'b0),
    .ba0_addr(ba0_addr), .ba1_addr(ba1_addr), .ba2_addr(ba2_addr), .ba3_addr(ba3_addr),
    .ba_rd(ba_rd), .ba_wr(ba_wr), .ba_dst(ba_dst), .ba_dok(ba_dok), .ba_rdy(ba_rdy), .ba_ack(ba_ack),
    .ba0_din(ba0_din), .ba1_din(ba1_din), .ba2_din(ba2_din), .ba3_din(ba3_din),
    .ba0_dsn(ba0_dsn), .ba1_dsn(ba1_dsn), .ba2_dsn(ba2_dsn), .ba3_dsn(ba3_dsn),
    .prog_data(prog_data), .prog_rdy(prog_rdy), .prog_ack(prog_ack), .prog_dst(prog_dst), .prog_dok(prog_dok),
    .prog_ba(prog_ba), .prog_we(prog_we), .prog_rd(prog_rd), .prog_mask(prog_mask), .prog_addr(prog_addr),
    .snd_left(audio_left), .snd_right(audio_right), .snd_vu(), .snd_peak(), .sample()
  );

  wire sdram_cs_n;
  wire [15:0] sdram_dq_bus;
  wire sdram_wr_active = (!sdram_cs_n && !sdram_ras && !sdram_cas) ? 1'b0 : (!sdram_cs_n && sdram_ras && !sdram_cas && !sdram_we);
  reg  sdram_wr_hold = 1'b0;
  always @(posedge clk96) begin
    if (!sdram_cs_n && sdram_ras && !sdram_cas && !sdram_we)
      sdram_wr_hold <= 1'b1;
    else if (!sdram_cs_n && (!sdram_ras || !sdram_cas))
      sdram_wr_hold <= 1'b0;
  end
  wire sdram_is_out = sdram_wr_active || sdram_wr_hold;
  assign sdram_dq_bus = sdram_is_out ? 16'hzzzz : sdram_dataIn;

  wire sdram_chip, sdram_both_cs;

  reg [12:0] rfsh_cnt = 13'd0;
  always @(posedge clk96) begin
    if (rst96) rfsh_cnt <= 13'd0;
    else if (rfsh_cnt == 13'd5999) rfsh_cnt <= 13'd0;
    else rfsh_cnt <= rfsh_cnt + 13'd1;
  end
  wire rfsh_sig = core_rst ? (rfsh_cnt == 13'd0) : ~LHBL;
  reg [1:0] u96_state = 2'd0;
  reg [1:0] u96_byte  = 2'd0;
  reg [1:0] u96_wait  = 2'd0;
  always @(posedge clk96) begin
    if (rst96) begin
      wr_busy_96    <= 1'b0;
      ioctl_wr_96   <= 1'b0;
      u96_state     <= 2'd0;
      u96_byte      <= 2'd0;
      u96_wait      <= 2'd0;
      ack_toggle_96 <= 1'b0;
    end else begin
      ioctl_wr_96 <= 1'b0;
      case (u96_state)
        2'd0: begin
          if (wr_start_96) begin
            wr_busy_96 <= 1'b1;
            u96_byte   <= 2'd0;
            u96_state  <= 2'd1;
          end
        end
        2'd1: begin
          ioctl_addr_r <= unpack_addr + {24'd0, u96_byte};
          case (u96_byte)
            2'd0: ioctl_dout_r <= unpack_data[7:0];
            2'd1: ioctl_dout_r <= unpack_data[15:8];
            2'd2: ioctl_dout_r <= unpack_data[23:16];
            2'd3: ioctl_dout_r <= unpack_data[31:24];
          endcase
          ioctl_wr_96 <= 1'b1;
          u96_wait    <= 2'd3;
          u96_state   <= 2'd2;
        end
        2'd2: begin
          if (u96_wait != 2'd0) u96_wait <= u96_wait - 2'd1;
          else u96_state <= 2'd3;
        end
        2'd3: begin
          if (!prog_we) begin
            if (u96_byte == 2'd3) begin
              wr_busy_96    <= 1'b0;
              ack_toggle_96 <= ~ack_toggle_96;
              u96_state     <= 2'd0;
            end else begin
              u96_byte  <= u96_byte + 2'd1;
              u96_state <= 2'd1;
            end
          end
        end
      endcase
    end
  end

  jtframe_sdram64 #(.AW(23), .HF(1), .MISTER(0), .BA0_AUTOPRECH(1)) u_sdram (
    .rst(rst96), .clk(clk96), .init(sdram_init),
    .ba0_addr(ba0_addr), .ba1_addr(ba1_addr), .ba2_addr(ba2_addr), .ba3_addr(ba3_addr),
    .rd(ba_rd), .wr(ba_wr),
    .ba0_din(ba0_din), .ba0_dsn(ba0_dsn),
    .ba1_din(ba1_din), .ba1_dsn(ba1_dsn),
    .ba2_din(ba2_din), .ba2_dsn(ba2_dsn),
    .ba3_din(ba3_din), .ba3_dsn(ba3_dsn),
    .rdy(ba_rdy), .ack(ba_ack), .dok(ba_dok), .dst(ba_dst),
    .prog_en(dwnld_busy), .prog_addr(prog_addr), .prog_rd(prog_rd), .prog_wr(prog_we),
    .prog_din(prog_data), .prog_dsn(prog_mask), .prog_ba(prog_ba),
    .prog_dst(prog_dst), .prog_dok(prog_dok), .prog_rdy(prog_rdy), .prog_ack(prog_ack),
    .rfsh(rfsh_sig), .dout(sdram_rdata),
    .sdram_dq(), .sdram_dq_in(sdram_dataIn), .sdram_dq_out(sdram_dataOut), .sdram_dq_oe(sdram_dataDir),
    .sdram_a(sdram_address), .sdram_dqml(sdram_dqm[0]), .sdram_dqmh(sdram_dqm[1]),
    .sdram_nwe(sdram_we), .sdram_ncas(sdram_cas), .sdram_nras(sdram_ras),
    .sdram_ncs(sdram_cs_n), .sdram_ba(sdram_bank), .sdram_cke(sdram_cke[0]),
    .sdram_chip(sdram_chip), .sdram_both_cs(sdram_both_cs)
  );

  assign sdram_cke[1]  = sdram_cke[0];
  assign sdram_cs      = sdram_both_cs ? {sdram_cs_n, sdram_cs_n} : (sdram_chip ? {sdram_cs_n, 1'b1} : {1'b1, sdram_cs_n});
  // sdram_dataOut & sdram_dataDir directly driven by u_sdram

  reg [8:0] x_cnt = 9'd0;
  reg lhbl_d = 1'b0;
  always @(posedge clk96) begin
    if (pxl_cen) begin
      lhbl_d <= LHBL;
      if (LHBL && !lhbl_d) x_cnt <= 9'd0;
      else if (LHBL) x_cnt <= x_cnt + 9'd1;
    end
  end

  wire active_360 = LHBL && LVBL && (x_cnt >= 9'd12) && (x_cnt < 9'd372);
  reg        pxl_tog_96 = 1'b0;
  reg [11:0] pxl_rgb_96 = 12'd0;
  always @(posedge clk96) begin
    if (pxl_cen && active_360) begin
      pxl_rgb_96 <= {cps_r[7:4], cps_g[7:4], cps_b[7:4]};
      pxl_tog_96 <= ~pxl_tog_96;
    end
  end

  reg [2:0]  pxl_sync_48 = 3'b0;
  reg [11:0] vid_rgb_48  = 12'd0;
  reg        vid_de_48   = 1'b0;
  reg [1:0]  vb_sync_48  = 2'b11;
  reg [1:0]  hb_sync_48  = 2'b11;
  always @(posedge clk48) begin
    pxl_sync_48 <= {pxl_sync_48[1:0], pxl_tog_96};
    vb_sync_48  <= {vb_sync_48[0], ~LVBL};
    hb_sync_48  <= {hb_sync_48[0], ~LHBL};
    if (pxl_sync_48[2] ^ pxl_sync_48[1]) begin
      vid_rgb_48 <= pxl_rgb_96;
      vid_de_48  <= 1'b1;
    end else begin
      vid_de_48  <= 1'b0;
    end
  end

  assign video_data_r     = vid_rgb_48[11:8];
  assign video_data_g     = vid_rgb_48[7:4];
  assign video_data_b     = vid_rgb_48[3:0];
  assign video_dataEnable = vid_de_48;
  assign video_vblank     = vb_sync_48[1];
  assign video_hblank     = hb_sync_48[1];

endmodule
