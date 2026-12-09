//
// User core top-level
//
// Instantiated by the real top-level: apf_top
//

`default_nettype none

module core_top (

    //
    // physical connections
    //

    ///////////////////////////////////////////////////
    // clock inputs 74.25mhz. not phase aligned, so treat these domains as asynchronous

    input wire clk_74a,  // mainclk1
    input wire clk_74b,  // mainclk1 

    ///////////////////////////////////////////////////
    // cartridge interface
    // switches between 3.3v and 5v mechanically
    // output enable for multibit translators controlled by pic32

    // GBA AD[15:8]
    inout  wire [7:0] cart_tran_bank2,
    output wire       cart_tran_bank2_dir,

    // GBA AD[7:0]
    inout  wire [7:0] cart_tran_bank3,
    output wire       cart_tran_bank3_dir,

    // GBA A[23:16]
    inout  wire [7:0] cart_tran_bank1,
    output wire       cart_tran_bank1_dir,

    // GBA [7] PHI#
    // GBA [6] WR#
    // GBA [5] RD#
    // GBA [4] CS1#/CS#
    //     [3:0] unwired
    inout  wire [7:4] cart_tran_bank0,
    output wire       cart_tran_bank0_dir,

    // GBA CS2#/RES#
    inout  wire cart_tran_pin30,
    output wire cart_tran_pin30_dir,
    // when GBC cart is inserted, this signal when low or weak will pull GBC /RES low with a special circuit
    // the goal is that when unconfigured, the FPGA weak pullups won't interfere.
    // thus, if GBC cart is inserted, FPGA must drive this high in order to let the level translators
    // and general IO drive this pin.
    output wire cart_pin30_pwroff_reset,

    // GBA IRQ/DRQ
    inout  wire cart_tran_pin31,
    output wire cart_tran_pin31_dir,

    // infrared
    input  wire port_ir_rx,
    output wire port_ir_tx,
    output wire port_ir_rx_disable,

    // GBA link port
    inout  wire port_tran_si,
    output wire port_tran_si_dir,
    inout  wire port_tran_so,
    output wire port_tran_so_dir,
    inout  wire port_tran_sck,
    output wire port_tran_sck_dir,
    inout  wire port_tran_sd,
    output wire port_tran_sd_dir,

    ///////////////////////////////////////////////////
    // cellular psram 0 and 1, two chips (64mbit x2 dual die per chip)

    output wire [21:16] cram0_a,
    inout  wire [ 15:0] cram0_dq,
    input  wire         cram0_wait,
    output wire         cram0_clk,
    output wire         cram0_adv_n,
    output wire         cram0_cre,
    output wire         cram0_ce0_n,
    output wire         cram0_ce1_n,
    output wire         cram0_oe_n,
    output wire         cram0_we_n,
    output wire         cram0_ub_n,
    output wire         cram0_lb_n,

    output wire [21:16] cram1_a,
    inout  wire [ 15:0] cram1_dq,
    input  wire         cram1_wait,
    output wire         cram1_clk,
    output wire         cram1_adv_n,
    output wire         cram1_cre,
    output wire         cram1_ce0_n,
    output wire         cram1_ce1_n,
    output wire         cram1_oe_n,
    output wire         cram1_we_n,
    output wire         cram1_ub_n,
    output wire         cram1_lb_n,

    ///////////////////////////////////////////////////
    // sdram, 512mbit 16bit

    output wire [12:0] dram_a,
    output wire [ 1:0] dram_ba,
    inout  wire [15:0] dram_dq,
    output wire [ 1:0] dram_dqm,
    output wire        dram_clk,
    output wire        dram_cke,
    output wire        dram_ras_n,
    output wire        dram_cas_n,
    output wire        dram_we_n,

    ///////////////////////////////////////////////////
    // sram, 1mbit 16bit

    output wire [16:0] sram_a,
    inout  wire [15:0] sram_dq,
    output wire        sram_oe_n,
    output wire        sram_we_n,
    output wire        sram_ub_n,
    output wire        sram_lb_n,

    ///////////////////////////////////////////////////
    // vblank driven by dock for sync in a certain mode

    input wire vblank,

    ///////////////////////////////////////////////////
    // i/o to 6515D breakout usb uart

    output wire dbg_tx,
    input  wire dbg_rx,

    ///////////////////////////////////////////////////
    // i/o pads near jtag connector user can solder to

    output wire user1,
    input  wire user2,

    ///////////////////////////////////////////////////
    // RFU internal i2c bus 

    inout  wire aux_sda,
    output wire aux_scl,

    ///////////////////////////////////////////////////
    // RFU, do not use
    output wire vpll_feed,


    //
    // logical connections
    //

    ///////////////////////////////////////////////////
    // video, audio output to scaler
    output wire [23:0] video_rgb,
    output wire        video_rgb_clock,
    output wire        video_rgb_clock_90,
    output wire        video_de,
    output wire        video_skip,
    output wire        video_vs,
    output wire        video_hs,

    output wire audio_mclk,
    input  wire audio_adc,
    output wire audio_dac,
    output wire audio_lrck,

    ///////////////////////////////////////////////////
    // bridge bus connection
    // synchronous to clk_74a
    output wire        bridge_endian_little,
    input  wire [31:0] bridge_addr,
    input  wire        bridge_rd,
    output reg  [31:0] bridge_rd_data,
    input  wire        bridge_wr,
    input  wire [31:0] bridge_wr_data,

    ///////////////////////////////////////////////////
    // controller data
    // 
    // key bitmap:
    //   [0]    dpad_up
    //   [1]    dpad_down
    //   [2]    dpad_left
    //   [3]    dpad_right
    //   [4]    face_a
    //   [5]    face_b
    //   [6]    face_x
    //   [7]    face_y
    //   [8]    trig_l1
    //   [9]    trig_r1
    //   [10]   trig_l2
    //   [11]   trig_r2
    //   [12]   trig_l3
    //   [13]   trig_r3
    //   [14]   face_select
    //   [15]   face_start
    // joy values - unsigned
    //   [ 7: 0] lstick_x
    //   [15: 8] lstick_y
    //   [23:16] rstick_x
    //   [31:24] rstick_y
    // trigger values - unsigned
    //   [ 7: 0] ltrig
    //   [15: 8] rtrig
    //
    input wire [15:0] cont1_key,
    input wire [15:0] cont2_key,
    input wire [15:0] cont3_key,
    input wire [15:0] cont4_key,
    input wire [31:0] cont1_joy,
    input wire [31:0] cont2_joy,
    input wire [31:0] cont3_joy,
    input wire [31:0] cont4_joy,
    input wire [15:0] cont1_trig,
    input wire [15:0] cont2_trig,
    input wire [15:0] cont3_trig,
    input wire [15:0] cont4_trig

);

  // not using the IR port, so turn off both the LED, and
  // disable the receive circuit to save power
  assign port_ir_tx              = 0;
  assign port_ir_rx_disable      = 1;

  // bridge endianness
  assign bridge_endian_little    = 0;

  // the cartridge slot is the Analogizer's (pocket_analogizer.sv, below), and with no
  // adapter or no analogizer.bin it is as the template leaves it, but bank0 out with the
  // MPU's debug UART on bank0[6] and its input on pin31
  wire TXDATA;                        // the UART's transmit data
  wire RXDATA;                        // its receive data, pin31's with no adapter

  // link port is input only
  assign port_tran_so            = 1'bz;
  assign port_tran_so_dir        = 1'b0;  // SO is output only
  assign port_tran_si            = 1'bz;
  assign port_tran_si_dir        = 1'b0;  // SI is input only
  assign port_tran_sck           = 1'bz;
  assign port_tran_sck_dir       = 1'b0;  // clock direction can change
  assign port_tran_sd            = 1'bz;
  assign port_tran_sd_dir        = 1'b0;  // SD is input and not used

  // tie off the rest of the pins we are not using
//  assign cram0_a                 = 'h0;
//  assign cram0_dq                = {16{1'bZ}};
//  assign cram0_clk               = 0;
//  assign cram0_adv_n             = 1;
//  assign cram0_cre               = 0;
//  assign cram0_ce0_n             = 1;
//  assign cram0_ce1_n             = 1;
//  assign cram0_oe_n              = 1;
//  assign cram0_we_n              = 1;
//  assign cram0_ub_n              = 1;
//  assign cram0_lb_n              = 1;
//
//  assign cram1_a                 = 'h0;
//  assign cram1_dq                = {16{1'bZ}};
//  assign cram1_clk               = 0;
//  assign cram1_adv_n             = 1;
//  assign cram1_cre               = 0;
//  assign cram1_ce0_n             = 1;
//  assign cram1_ce1_n             = 1;
//  assign cram1_oe_n              = 1;
//  assign cram1_we_n              = 1;
//  assign cram1_ub_n              = 1;
//  assign cram1_lb_n              = 1;

  // assign dram_a                  = 'h0;
  // assign dram_ba                 = 'h0;
  // assign dram_dq                 = {16{1'bZ}};
  // assign dram_dqm                = 'h0;
  // assign dram_clk                = 'h0;
  // assign dram_cke                = 'h0;
  // assign dram_ras_n              = 'h1;
  // assign dram_cas_n              = 'h1;
  // assign dram_we_n               = 'h1;

//  assign sram_a                  = 'h0;
//  assign sram_dq                 = {16{1'bZ}};
//  assign sram_oe_n               = 1;
//  assign sram_we_n               = 1;
//  assign sram_ub_n               = 1;
//  assign sram_lb_n               = 1;

	wire   [31:0]				CORE_OUTPUT;
	wire   [31:0]				CORE_INPUT;

  assign dbg_tx                  = 1'bZ;
  assign user1                   = 1'bZ;
  assign aux_scl                 = 1'bZ;
  assign vpll_feed               = 1'bZ;

	wire [31:0] 	mpu_reg_bridge_rd_data;
	wire [31:0] 	mpu_ram_bridge_rd_data;
	wire [31:0]  	mpu_scrachram_bridge_rd_data;
	wire [31:0]  	mpu_psram_bridge_rd_data;

  // (a save state's: state_bridge.sv, below)
  // the drive's block in a save state's file: a read of it fetches the MPU's word for the next read to take, as APF
  // reads one word ahead; a write of it goes to the MPU's RAM
  wire        ss_blk_addr = bridge_addr[31:11] == 21'h080001;	// 0x40000800 to 0x40000FFF
  wire [31:0] mpu_bridge_addr = ss_blk_addr ? {20'h8000F, 1'b0, bridge_addr[10:0]} : bridge_addr;
  wire [31:0] ss_blk_q, ss_bridge_rd_data;
  reg         ss_blk_rd = 0, ss_blk_last = 0, ss_rd_old = 0;
  always @(posedge clk_74a) begin
    ss_rd_old <= bridge_rd;
    ss_blk_rd <= 0;
    if (bridge_rd & ~ss_rd_old && bridge_addr[31:28] == 4'h4) begin
      ss_blk_last <= ss_blk_addr;
      ss_blk_rd <= ss_blk_addr;
    end
  end

	
	wire [2:0]		video_slot_output;
  // for bridge write data, we just broadcast it to all bus devices
  // for bridge read data, we have to mux it
  // add your own devices here
  

parameter SIZE_BRAM_256 			= 6;
parameter SIZE_BRAM_512 			= 7;
parameter SIZE_BRAM_1k 				= 8;
parameter SIZE_BRAM_2k 				= 9;
parameter SIZE_BRAM_4k 				= 10;
parameter SIZE_BRAM_8k 				= 11;
parameter SIZE_BRAM_16k 			= 12;
parameter SIZE_BRAM_32k 			= 13;
parameter SIZE_BRAM_64k 			= 14;
parameter SIZE_BRAM_128k 			= 15;

parameter MPU_BRAM_SIZE 			= SIZE_BRAM_64k;
parameter MPU_SCRATCH_BRAM_SIZE 	= SIZE_BRAM_16k;

parameter CORE_REG_ADDRESS 		= 8'h00;
parameter CORE_DATA_ADDRESS 		= 8'h20;

parameter MPU_BRAM_ADDRESS			= 8'h80;
parameter MPU_SCRACHRAM_ADDRESS	= 8'h81;
parameter MPU_PSRAM_ADDRESS		= 8'h82;
parameter MPU_REG_ADDRESS 			= 8'hf0;

parameter CMD_REG_ADDRESS 			= 8'hf8;
  
  
  always @(*) begin
    case (bridge_addr[31:24])
      default: begin
        bridge_rd_data <= 0;
      end
      CORE_DATA_ADDRESS : begin
        bridge_rd_data <= sd_read_data;
      end
		MPU_BRAM_ADDRESS : begin
        bridge_rd_data <= mpu_ram_bridge_rd_data;
      end
		MPU_SCRACHRAM_ADDRESS : begin
        bridge_rd_data <= mpu_scrachram_bridge_rd_data;
      end
		MPU_PSRAM_ADDRESS : begin
        bridge_rd_data <= mpu_psram_bridge_rd_data;
      end
		MPU_REG_ADDRESS : begin
        bridge_rd_data <= mpu_reg_bridge_rd_data;
      end
      CMD_REG_ADDRESS : begin
        bridge_rd_data <= cmd_bridge_rd_data;
      end
      8'h40 : begin
        // a save state's file; the drive's block, by the read the data answers, the MPU's
        bridge_rd_data <= ss_blk_last ? ss_blk_q : ss_bridge_rd_data;
      end
    endcase
  end

  always @(posedge clk_74a) begin
    if (reset_delay > 0) begin
      reset_delay <= reset_delay - 1;
    end

    if (bridge_wr && bridge_addr[31:24] == CORE_REG_ADDRESS) begin
      casex (bridge_addr[15:0])
        16'h0050: begin
          reset_delay <= 32'h100000;
        end
        16'h0100: begin
          turbo_tap_enable <= bridge_wr_data[0];
        end
        16'h0104: begin
          button6_enable <= bridge_wr_data[0];
        end
        16'h0108: begin
          button1_turbo_speed <= bridge_wr_data[1:0];
        end
        16'h010C: begin
          button2_turbo_speed <= bridge_wr_data[1:0];
        end
        16'h0110: begin
          skip_run_enable <= bridge_wr_data[0];
        end
        16'h0200: begin
          overscan_enable <= bridge_wr_data[0];
        end
        16'h0204: begin
          extra_sprites_enable <= bridge_wr_data[0];
        end
        // bit 1 the Composite Blend tick; bit 0 Raw RGB Color, out of the menu, so always 0
        16'h0208: begin
          raw_rgb_enable <= bridge_wr_data[0];
          composite_blend <= bridge_wr_data[1];
        end
        16'h0300: begin
          master_audio_boost <= bridge_wr_data[1:0];
        end
        // Audio Boost, one Core Settings list for both (bit 0 the ADPCM, bit 1 the CD): the
        // Pocket shows only so many lines, and CD Debug had dropped off the bottom
        16'h0304: begin
          adpcm_audio_boost <= bridge_wr_data[0];
          cd_audio_boost <= bridge_wr_data[1];
        end
      endcase
    end
  end
  
  /******************************************************
  
	Command Core
  
  ******************************************************/

	//
	// host/target command handler
	//
	wire reset_n;  // driven by host commands, can be used as core-wide reset
	wire [31:0] cmd_bridge_rd_data;

	// bridge host commands
	// synchronous to clk_74a
	// Held until the MB128's PSRAM is set up, about 0.2 ms after the lock, as the Pocket may
	// load the save straight after boot (mb128_psram.sv). Up to 8 Nov 2026 it was held 14 ms,
	// for a clear of the whole chip, and the Pocket's start gave "Error in framework, RS:
	// Host commands ignored" on many starts; the template holds only for the lock. The lock
	// through a synchroniser, as the template has it: it comes from another clock.
	wire [3:0] psram_status, psram_status_s;
	wire pll_core_locked_s;		// (its synch_3 is after the PLL, below)
	wire status_boot_done = pll_core_locked_s & psram_status_s[2];
	wire status_setup_done = pll_core_locked_s & psram_status_s[2];  // rising edge triggers a target command
	wire status_running = reset_n;  // we are running as soon as reset_n goes high

	wire            dataslot_requestread;
	wire    [15:0]  dataslot_requestread_id;
	wire            dataslot_requestread_ack = 1;
	wire            dataslot_requestread_ok = 1;

	wire            dataslot_requestwrite;
	wire    [15:0]  dataslot_requestwrite_id;
	wire    [31:0]  dataslot_requestwrite_size;
	wire            dataslot_requestwrite_ack = 1;
	wire            dataslot_requestwrite_ok = 1;

	wire            dataslot_update;
	wire    [15:0]  dataslot_update_id;
	wire    [31:0]  dataslot_update_size;
	wire 	  [15:0]	 dataslot_update_size_lba48;

	wire            dataslot_allcomplete;

	wire savestate_supported;
	wire [31:0] savestate_addr;
	wire [31:0] savestate_size;
	wire [31:0] savestate_maxloadsize;

	wire savestate_start;
	wire savestate_start_ack;
	wire savestate_start_busy;
	wire savestate_start_ok;
	wire savestate_start_err;

	wire savestate_load;
	wire savestate_load_ack;
	wire savestate_load_busy;
	wire savestate_load_ok;
	wire savestate_load_err;

	wire osnotify_inmenu;
	wire [15:0] host_cmd_last;
	wire host_cmd_p0, host_cmd_tog;

	wire     [31:0] rtc_epoch_seconds;
	wire     [31:0] rtc_date_bcd;
	wire     [31:0] rtc_time_bcd;
	wire            rtc_valid;


	wire            target_dataslot_read;       
	wire            target_dataslot_write;
	wire 				 target_dataslot_enableLBA48;
	wire 				 target_dataslot_flush;
	wire 				 target_dataslot_Get_filename;
	wire 				 target_dataslot_Open_file;

	wire            target_dataslot_ack;        
	wire            target_dataslot_done;
	wire    [5:0]   target_dataslot_err;
	wire    [7:0]   target_wd_count;	// the bridge's commands asked again (core_bridge_cmd.v), for the CD Debug overlay

	wire     [15:0] target_dataslot_id;
	wire     [31:0] target_dataslot_slotoffset;
	wire 		[15:0] target_dataslot_slotoffsetLBA48;
	wire     [31:0] target_dataslot_bridgeaddr;
	wire     [31:0] target_dataslot_length;

	// bridge target commands
	// synchronous to clk_74a
	wire  [35:0] EXT_BUS;

	// bridge data slot access

	wire [9:0]  datatable_addr;
	wire 		  datatable_wren;

	wire        datatable_rden;
	wire [31:0] datatable_data;
	wire [31:0] datatable_q;

core_bridge_cmd icb (

    .clk                    		( clk_74a ),
    .reset_n                		( reset_n ),
	 .clk_sys					 		( clk_74a ),

    .bridge_endian_little   		( bridge_endian_little ),
    .bridge_addr            		( bridge_addr ),
    .bridge_rd              		( bridge_rd ),
    .bridge_rd_data         		( cmd_bridge_rd_data ),
    .bridge_wr              		( bridge_wr ),
    .bridge_wr_data         		( bridge_wr_data ),
    
    .status_boot_done       		( status_boot_done ),
    .status_setup_done      		( status_setup_done ),
    .status_running         		( status_running ),

    .dataslot_requestread       	( dataslot_requestread ),
    .dataslot_requestread_id    	( dataslot_requestread_id ),
    .dataslot_requestread_ack   	( dataslot_requestread_ack ),
    .dataslot_requestread_ok    	( dataslot_requestread_ok ),

    .dataslot_requestwrite      	( dataslot_requestwrite ),
    .dataslot_requestwrite_id   	( dataslot_requestwrite_id ),
    .dataslot_requestwrite_size 	( dataslot_requestwrite_size ),
    .dataslot_requestwrite_ack  	( dataslot_requestwrite_ack ),
    .dataslot_requestwrite_ok   	( dataslot_requestwrite_ok ),

    .dataslot_update            	( dataslot_update ),
    .dataslot_update_id         	( dataslot_update_id ),
    .dataslot_update_size       	( dataslot_update_size ),
    .dataslot_update_size_lba48 	( dataslot_update_size_lba48 ),
    
    .dataslot_allcomplete   		( dataslot_allcomplete ),

    .rtc_epoch_seconds      		( rtc_epoch_seconds ),
    .rtc_date_bcd           		( rtc_date_bcd ),
    .rtc_time_bcd           		( rtc_time_bcd ),
    .rtc_valid              		( rtc_valid ),
    
    .savestate_supported    		( savestate_supported ),
    .savestate_addr         		( savestate_addr ),
    .savestate_size         		( savestate_size ),
    .savestate_maxloadsize  		( savestate_maxloadsize ),

    .savestate_start        		( savestate_start ),
    .savestate_start_ack    		( savestate_start_ack ),
    .savestate_start_busy   		( savestate_start_busy ),
    .savestate_start_ok     		( savestate_start_ok ),
    .savestate_start_err    		( savestate_start_err ),

    .savestate_load         		( savestate_load ),
    .savestate_load_ack     		( savestate_load_ack ),
    .savestate_load_busy    		( savestate_load_busy ),
    .savestate_load_ok      		( savestate_load_ok ),
    .savestate_load_err     		( savestate_load_err ),

    .osnotify_inmenu        		( osnotify_inmenu ),
    .host_cmd_last          		( host_cmd_last ),
    .host_cmd_p0            		( host_cmd_p0 ),
    .host_cmd_tog           		( host_cmd_tog ),
    
    .target_dataslot_read       	( target_dataslot_read ),
    .target_dataslot_write      	( target_dataslot_write ),
	 
	 .target_dataslot_enableLBA48	( target_dataslot_enableLBA48 ),
	 .target_dataslot_flush			( target_dataslot_flush ),
	 .target_dataslot_Get_filename( target_dataslot_Get_filename ),
	 .target_dataslot_Open_file	( target_dataslot_Open_file ),

    .target_dataslot_ack        	( target_dataslot_ack ),
    .target_dataslot_done       	( target_dataslot_done ),
    .target_dataslot_err        	( target_dataslot_err ),

    .target_dataslot_id         	( target_dataslot_id ),
    .target_dataslot_slotoffset 	( target_dataslot_slotoffset ),
	 .target_dataslot_slotoffsetLBA48 ( target_dataslot_slotoffsetLBA48 ),
    .target_dataslot_bridgeaddr 	( target_dataslot_bridgeaddr ),
    .target_dataslot_length     	( target_dataslot_length ),

    .datatable_addr         		( datatable_addr ),
    .datatable_wren         		( datatable_wren ),
    .datatable_rden         		( datatable_rden ),
    .datatable_data         		( datatable_data ),
    .datatable_q            		( datatable_q ),

    .target_wd_count        		( target_wd_count )

);

  /******************************************************
  
	DataSlots Core
  
  ******************************************************/

  wire ioctl_download;	// syscard_slots, below
  // slot 100, the game: a CUE or a HuCard, loaded by the Pocket at 0x30000000 before the
  // core starts (data.json), into the SDRAM beside the system card (main.sv). The request's
  // id stays until the next, so the load ends at the next request or at all-complete.
  reg hucard_download = 0;
  reg save_download = 0;
  reg is_sgx = 0;
  wire ioctl_wr;
  wire [23:0] ioctl_addr;
  wire [15:0] ioctl_dout;
  // the two loaders' words, the system card's at 0x1 and slot 100's at 0x3: one is ever loading
  wire ioctl_wr_c, ioctl_wr_h;
  wire [23:0] ioctl_addr_c, ioctl_addr_h;
  wire [15:0] ioctl_dout_c, ioctl_dout_h;
  // The data must stay the last word's after its strobe, as one loader's does: the SDRAM
  // (rtl/sdram.sv) takes it at its next idle state, which can come after the strobe has
  // fallen. So the choice is the loader that last wrote (ioctl_sel_h, below the clocks),
  // not the strobe: chosen by the strobe, every HuCard word could be written as the system
  // card loader's last, and a HuCard showed a blank screen on the Pocket.
  reg  ioctl_sel_h = 0;
  wire ioctl_use_h = ioctl_wr_h | (ioctl_sel_h & ~ioctl_wr_c);
  assign ioctl_wr   = ioctl_wr_c | ioctl_wr_h;
  assign ioctl_addr = ioctl_use_h ? ioctl_addr_h : ioctl_addr_c;
  assign ioctl_dout = ioctl_use_h ? ioctl_dout_h : ioctl_dout_c;

syscard_slots syscard_slots (
    .clk(clk_74a),
    .wr_id(dataslot_requestwrite_id),
    .rd_id(dataslot_requestread_id),
    .download(ioctl_download)
);
always @(posedge clk_74a) begin
  hucard_download <= dataslot_requestwrite_id == 100 && !dataslot_allcomplete;
  save_download 	<= dataslot_requestwrite_id == 2 	|| dataslot_requestread_id == 2;
end

  wire [31:0] sd_read_data;

  wire sd_rd;
  wire sd_wr;
  wire [15:0] sd_buff_din;
  wire [15:0] sd_buff_dout;

  wire [24:0] sd_buff_addr = sd_wr ? sd_buff_addr_in : sd_buff_addr_out;
  wire [24:0] sd_buff_addr_in;
  wire [24:0] sd_buff_addr_out;

  /******************************************************
  
	MPU Core
  
  ******************************************************/
  
  

wire reset_mpu_l;
wire IO_OSD;

MPU_AFP_CORE #(
  .MPU_BRAM_ADDRESS			( MPU_BRAM_ADDRESS ), // This sets the location on the APF bus to watch out for
  .MPU_BRAM_SIZE 				( MPU_BRAM_SIZE ), //Address lines for the memory array
  .MPU_PSRAM_ADDRESS			( MPU_PSRAM_ADDRESS ),
  .MPU_SCRACHRAM_ADDRESS	( MPU_SCRACHRAM_ADDRESS ),
  .MPU_SCRATCH_BRAM_SIZE	( MPU_SCRATCH_BRAM_SIZE )
) MPU_AFP_CORE(
		// Controls for the MPU
		.clk_mpu								( clk_74a ), 							// Clock of the MPU itself
		.clk_sys								( clk_sys_42_95 ),
		.clk_74a								( clk_74a ),							// Clock of the APF Bus
		.reset_n								( status_running),							// Reset from the APF System
		.reset_out							( reset_mpu_l ),						// Able to restart the core from the MPU if required
		
		// APF Bus controll
		.bridge_addr            		( mpu_bridge_addr ),
		.bridge_rd              		( bridge_rd ),
		.mpu_reg_bridge_rd_data       ( mpu_reg_bridge_rd_data ),		// Used for interactions
		.mpu_ram_bridge_rd_data       ( mpu_ram_bridge_rd_data ),		// Used for ram up/download	
		.mpu_scrachram_bridge_rd_data	( mpu_scrachram_bridge_rd_data ),
		.mpu_psram_bridge_rd_data		( mpu_psram_bridge_rd_data ),
		.bridge_wr              		( bridge_wr ),
		.bridge_wr_data         		( bridge_wr_data ),
		.blk_rd							( ss_blk_rd ),
		.blk_addr						( {12'h00F, 1'b0, bridge_addr[10:0]} ),
		.blk_q							( ss_blk_q ),
	  
	   // Debugging to the Cart	
		.rxd									( RXDATA ),
		.txd									( TXDATA ),
		
		// APF Controller access if required
		
		.cont1_key          				( cont1_key ),
		.cont2_key          				( cont2_key ),
		.cont3_key          				( cont3_key ),
		.cont4_key          				( cont4_key ),
		.cont1_joy          				( cont1_joy ),
		.cont2_joy          				( cont2_joy ),
		.cont3_joy          				( cont3_joy ),
		.cont4_joy          				( cont4_joy ),
		.cont1_trig         				( cont1_trig ),
		.cont2_trig         				( cont2_trig ),
		.cont3_trig         				( cont3_trig ),
		.cont4_trig         				( cont4_trig ),
		
		
		// MPU Controlls to the APF
		
		.dataslot_update            	( dataslot_update ),
		.dataslot_update_id         	( dataslot_update_id ),
		.dataslot_update_size       	( dataslot_update_size ),
		.dataslot_update_size_lba48 	( dataslot_update_size_lba48 ),
	  
		.target_dataslot_read       	( target_dataslot_read ),
		.target_dataslot_write      	( target_dataslot_write ),
		.target_dataslot_enableLBA48	( target_dataslot_enableLBA48 ),
		.target_dataslot_flush			( target_dataslot_flush ),
		.target_dataslot_Get_filename	( target_dataslot_Get_filename ),
		.target_dataslot_Open_file		( target_dataslot_Open_file ),

		.target_dataslot_ack        	( target_dataslot_ack ),
		.target_dataslot_done       	( target_dataslot_done ),
		.target_dataslot_err        	( target_dataslot_err ),
		.target_wd_count        		( target_wd_count ),

		.target_dataslot_id         		( target_dataslot_id ),
		.target_dataslot_slotoffset 		( target_dataslot_slotoffset ),
		.target_dataslot_slotoffsetLBA48 (target_dataslot_slotoffsetLBA48),
		.target_dataslot_bridgeaddr 		( target_dataslot_bridgeaddr ),
		.target_dataslot_length     		( target_dataslot_length ),

		.datatable_addr         		( datatable_addr ),
		.datatable_wren         		( datatable_wren ),
		.datatable_rden         		( datatable_rden ),
		.datatable_data         		( datatable_data ),
		.datatable_q            		( datatable_q ),
		
		// Core interactions
		.IO_UIO       						( EXT_BUS[34] ),
		.IO_OSD      						( EXT_BUS[35] ),
		.IO_STROBE    						( EXT_BUS[33] ),
		.IO_WAIT      						( EXT_BUS[32] ),
		.IO_DIN       						( EXT_BUS[15:0] ),
		.IO_DOUT      						( EXT_BUS[31:16] ),
		.IO_WIDE								( 1'b1 ),
		.CORE_OUTPUT						(CORE_OUTPUT),
		.CORE_INPUT							(CORE_INPUT)
	 
	 );

  // CORE_OUTPUT[6]: the firmware reading the system card from common to 0x10000000 when the
  // core's own folder has none (app/pcecd.cpp's pcecd_bios_common), the console held in reset.
  // Its words come through the same loader as the Pocket's own load, and the load is up over
  // the whole read, so main.sv's write address and state_engine.sv's size and sum start at its
  // rise as they do for the Pocket's.
  wire ioctl_download_s;
  wire hucard_download_s;
  synch_3 hucard_download_sync (hucard_download, hucard_download_s, clk_mem_85_91);
  wire save_download_s;
  wire is_sgx_s;

  synch_3 #(
      .WIDTH(3)
  ) download_s (
      {ioctl_download | CORE_OUTPUT[6], save_download, is_sgx},
      {ioctl_download_s, save_download_s, is_sgx_s},
      clk_mem_85_91
  );


  data_loader #(
      .ADDRESS_MASK_UPPER_4(4'h1),
      .ADDRESS_SIZE(24),
      .OUTPUT_WORD_SIZE(2),

      .WRITE_MEM_CLOCK_DELAY(32),
      .WRITE_MEM_EN_CYCLE_LENGTH(16)
  ) data_loader (
      .clk_74a(clk_74a),
      .clk_memory(clk_mem_85_91),

      .bridge_wr(bridge_wr),
      .bridge_endian_little(bridge_endian_little),
      .bridge_addr(bridge_addr),
      .bridge_wr_data(bridge_wr_data),

      .write_en  (ioctl_wr_c),
      .write_addr(ioctl_addr_c),
      .write_data(ioctl_dout_c)
  );

  data_loader #(
      .ADDRESS_MASK_UPPER_4(4'h3),
      .ADDRESS_SIZE(24),
      .OUTPUT_WORD_SIZE(2),

      .WRITE_MEM_CLOCK_DELAY(32),
      .WRITE_MEM_EN_CYCLE_LENGTH(16)
  ) hucard_loader (
      .clk_74a(clk_74a),
      .clk_memory(clk_mem_85_91),

      .bridge_wr(bridge_wr),
      .bridge_endian_little(bridge_endian_little),
      .bridge_addr(bridge_addr),
      .bridge_wr_data(bridge_wr_data),

      .write_en  (ioctl_wr_h),
      .write_addr(ioctl_addr_h),
      .write_data(ioctl_dout_h)
  );

  data_loader #(
      .ADDRESS_MASK_UPPER_4(4'h2),
      .ADDRESS_SIZE(24),
      .OUTPUT_WORD_SIZE(2),

      .WRITE_MEM_CLOCK_DELAY(16),
      .WRITE_MEM_EN_CYCLE_LENGTH(8)
  ) save_data_loader (
      .clk_74a(clk_74a),
      .clk_memory(clk_sys_42_95),

      .bridge_wr(bridge_wr),
      .bridge_endian_little(bridge_endian_little),
      .bridge_addr(bridge_addr),
      .bridge_wr_data(bridge_wr_data),

      .write_en  (sd_wr),
      .write_addr(sd_buff_addr_in),
      .write_data(sd_buff_dout)
  );

  data_unloader #(
      .ADDRESS_MASK_UPPER_4(4'h2),
      .ADDRESS_SIZE(25),
      .INPUT_WORD_SIZE(2),

      .READ_MEM_CLOCK_DELAY(16)
  ) save_data_unloader (
      .clk_74a(clk_74a),
      .clk_memory(clk_sys_42_95),

      .bridge_rd(bridge_rd),
      .bridge_endian_little(bridge_endian_little),
      .bridge_addr(bridge_addr),
      .bridge_rd_data(sd_read_data),

      .read_en  (sd_rd),
      .read_addr(sd_buff_addr_out),
      .read_data(sd_buff_din)
  );

  wire [15:0] cont1_key_s;
  wire [15:0] cont2_key_s;
  wire [15:0] cont3_key_s;
  wire [15:0] cont4_key_s;

  synch_3 #(
      .WIDTH(16)
  ) cont1_s (
      cont1_key,
      cont1_key_s,
      clk_sys_42_95
  );

  synch_3 #(
      .WIDTH(16)
  ) cont2_s (
      cont2_key,
      cont2_key_s,
      clk_sys_42_95
  );

  synch_3 #(
      .WIDTH(16)
  ) cont3_s (
      cont3_key,
      cont3_key_s,
      clk_sys_42_95
  );

  synch_3 #(
      .WIDTH(16)
  ) cont4_s (
      cont4_key,
      cont4_key_s,
      clk_sys_42_95
  );

  // Each player's controls: the Pocket's, or an Analogizer's SNAC controller where
  // analogizer.bin gives it that player (pocket_analogizer.sv), in the same order
  wire [15:0] key1_s, key2_s, key3_s, key4_s;
  wire anz_pocket_off;                // the Pocket's own screen black, analogizer.bin's

  // Settings

  reg turbo_tap_enable = 0;
  reg button6_enable = 0;
  reg [1:0] button1_turbo_speed = 0;
  reg [1:0] button2_turbo_speed = 0;
  reg skip_run_enable = 0;

  reg overscan_enable = 0;
  reg extra_sprites_enable = 0;
  reg raw_rgb_enable = 0;
  reg composite_blend = 0;
  wire mb128_enable = CORE_OUTPUT[2];  // the firmware's, as it sizes the save from the same setting

  reg cd_audio_boost = 0;
  reg adpcm_audio_boost = 0;
  reg [1:0] master_audio_boost = 0;

  reg [31:0] reset_delay = 0;

  // Sync

  wire turbo_tap_enable_s;
  wire button6_enable_s;
  wire [1:0] button1_turbo_speed_s;
  wire [1:0] button2_turbo_speed_s;
  wire skip_run_enable_s;

  wire overscan_enable_s;
  wire extra_sprites_enable_s;
  wire raw_rgb_enable_s;
  wire composite_blend_s;
  wire mb128_enable_s;

  wire cd_audio_boost_s;
  wire adpcm_audio_boost_s;
  wire [1:0] master_audio_boost_s;

  synch_3 #(
      .WIDTH(16)
  ) settings_s (
      {
        turbo_tap_enable,
        button6_enable,
        button1_turbo_speed,
        button2_turbo_speed,
        skip_run_enable,
        overscan_enable,
        extra_sprites_enable,
        raw_rgb_enable,
        composite_blend,
        mb128_enable,
        cd_audio_boost,
        adpcm_audio_boost,
        master_audio_boost
      },
      {
        turbo_tap_enable_s,
        button6_enable_s,
        button1_turbo_speed_s,
        button2_turbo_speed_s,
        skip_run_enable_s,
        overscan_enable_s,
        extra_sprites_enable_s,
        raw_rgb_enable_s,
        composite_blend_s,
        mb128_enable_s,
        cd_audio_boost_s,
        adpcm_audio_boost_s,
        master_audio_boost_s
      },
      clk_sys_42_95
  );

  synch_3 #(
      .WIDTH(4)
  ) psram_status_sync (
      psram_status,
      psram_status_s,
      clk_74a
  );

  // ---- save states: the Pocket's bridge to main.sv's state_engine.sv ----
  // The file is the 0x4 window, 0x40000000. Its bytes 0x800 to 0xFFF are the drive's block, the
  // MPU's RAM from 0xF000, read and written there through MPU_AFP_CORE. Offered to the Pocket
  // since 6 Nov 2026, with core.json's sleep_supported.
  wire        ss_save, ss_load, ss_go, ss_rd, ss_wr;
  wire  [1:0] ss_status;
  wire [20:0] ss_addr, ss_words;
  wire [15:0] ss_do, ss_di;
  wire [31:0] ss_card_size, ss_card_sum, ss_hu_size, ss_hu_sum;
  // the firmware's word that slot 100's file is a HuCard, which the console then reads
  wire hucard_s;
  synch_3 hucard_sync (CORE_OUTPUT[5], hucard_s, clk_sys_42_95);

  // The Arcade System and MB128 settings as the Pocket writes them to 0xF0000004 (the MPU's
  // mpu_reg_1, bits 1 and 3), for the save states: CORE_OUTPUT has them only once the firmware
  // runs, and a wake's file comes before that, which refused any state with either and would
  // have dropped their regions. From interact.json's defaults (Arcade System on) until written.
  reg   [1:0] ss_setting = 2'b01;			// {MB128, Arcade System}
  wire        ss_set_mb128, ss_set_ac;
  always @(posedge clk_74a) if (bridge_wr && bridge_addr == 32'hF0000004) ss_setting <= {bridge_wr_data[3], bridge_wr_data[1]};
  synch_3 #(.WIDTH(2)) ss_setting_sync (ss_setting, {ss_set_mb128, ss_set_ac}, clk_sys_42_95);

  // The Pocket's menu open (host command 0x00B0), recorded in a save's header; the console runs
  // on behind the menu as before.
  wire ss_menu;
  synch_3 #(.WIDTH(1)) ss_menu_sync (osnotify_inmenu, ss_menu, clk_sys_42_95);

  // Each host command as it starts, on clk_sys: a pulse with the command and its first
  // parameter's bit 0, taken two clocks after the toggle so the held command has settled.
  // A save's header records what came before its ask, and a Savestate query (0x00A0 without
  // its start bit) blanks the picture until the ask (state_engine.sv).
  wire [17:0] ss_cmd_s;
  synch_3 #(.WIDTH(18)) ss_cmd_sync ({host_cmd_tog, host_cmd_p0, host_cmd_last}, ss_cmd_s, clk_sys_42_95);
  reg   [1:0] ss_cmd_tog_d = 0;
  reg         ss_cmd_new = 0;
  reg  [16:0] ss_cmd = 0;
  always @(posedge clk_sys_42_95) begin
    ss_cmd_tog_d <= {ss_cmd_tog_d[0], ss_cmd_s[17]};
    ss_cmd_new <= 0;
    if (ss_cmd_tog_d[1] != ss_cmd_tog_d[0]) begin ss_cmd_new <= 1; ss_cmd <= ss_cmd_s[16:0]; end
  end

  assign savestate_supported   = 1'b1;
  assign savestate_addr        = 32'h40000000;
  assign savestate_size        = {10'd0, ss_words, 1'b0};
  assign savestate_maxloadsize = 32'h00290000;

  state_bridge state_bridge (
      .clk_74a(clk_74a),
      .clk_sys(clk_sys_42_95),
      .bridge_endian_little(bridge_endian_little),
      .bridge_addr(bridge_addr),
      .bridge_rd(bridge_rd),
      .bridge_rd_data(ss_bridge_rd_data),
      .bridge_wr(bridge_wr),
      .bridge_wr_data(bridge_wr_data),
      .savestate_start(savestate_start),
      .savestate_start_ack(savestate_start_ack),
      .savestate_start_busy(savestate_start_busy),
      .savestate_start_ok(savestate_start_ok),
      .savestate_start_err(savestate_start_err),
      .savestate_load(savestate_load),
      .savestate_load_ack(savestate_load_ack),
      .savestate_load_busy(savestate_load_busy),
      .savestate_load_ok(savestate_load_ok),
      .savestate_load_err(savestate_load_err),
      .card_size(ss_card_size),
      .card_sum(ss_card_sum),
      .hu_size(ss_hu_size),
      .hu_sum(ss_hu_sum),
      .hucard(hucard_s),
      .mb128_on(ss_set_mb128),
      .ac_on(ss_set_ac),
      .ss_words(ss_words),
      .ss_save(ss_save),
      .ss_load(ss_load),
      .ss_go(ss_go),
      .ss_status(ss_status),
      .ss_addr(ss_addr),
      .ss_rd(ss_rd),
      .ss_do(ss_do),
      .ss_wr(ss_wr),
      .ss_di(ss_di),
      .pause_lift()
  );

  // the CD Debug overlay's P: {ADPCM cleared, MB128 cleared, ADPCM test words, MB128's}
  // a save state's drive (state_engine.sv, the firmware's pcecd.cpp): CORE_INPUT[4] park,
  // [5] a load's words all in, [6] the park is a load's; CORE_OUTPUT[3] parked, [4] its block read back
  wire ss_drv_park, ss_drv_in, ss_drv_load, ss_drv_park_s, ss_drv_in_s, ss_drv_load_s, ss_drv_parked_s, ss_drv_restored_s;
  synch_3 #(.WIDTH(3)) ss_drv_in_sync ({ss_drv_load, ss_drv_in, ss_drv_park}, {ss_drv_load_s, ss_drv_in_s, ss_drv_park_s}, clk_74a);
  synch_3 #(.WIDTH(2)) ss_drv_out_sync (CORE_OUTPUT[4:3], {ss_drv_restored_s, ss_drv_parked_s}, clk_sys_42_95);
  // [18:7] the engine's refused saves: the count, and what the last one waited on (state_engine.sv's
  // seen bits), for the CD Debug overlay. They change only at a refusal, so a read torn across the
  // clocks is wrong for one look at most.
  wire [11:0] ss_refused, ss_refused_s;
  synch_3 #(.WIDTH(12)) ss_refused_sync (ss_refused, ss_refused_s, clk_74a);
  assign CORE_INPUT = {13'd0, ss_refused_s, ss_drv_load_s, ss_drv_in_s, ss_drv_park_s, psram_status_s};

  wire [15:0] audio_l;
  wire [15:0] audio_r;

  wire border;

  pce pce (
      .clk_sys_42_95(clk_sys_42_95),
      .clk_mem_85_91(clk_mem_85_91),

      .core_reset(~reset_mpu_l),
      .pll_core_locked(pll_core_locked),

      .sgx(CORE_OUTPUT[0]),
		.AC_EN(CORE_OUTPUT[1]),

      // Input
      .p1_button_1(key1_s[4]),
      .p1_button_2(key1_s[5]),
      .p1_button_3(key1_s[6]),
      .p1_button_4(key1_s[7]),
      .p1_button_5(key1_s[8]),
      .p1_button_6(key1_s[9]),
      .p1_button_select(key1_s[14]),
      .p1_button_start(key1_s[15]),
      .p1_dpad_up(key1_s[0]),
      .p1_dpad_down(key1_s[1]),
      .p1_dpad_left(key1_s[2]),
      .p1_dpad_right(key1_s[3]),

      .p2_button_1(key2_s[4]),
      .p2_button_2(key2_s[5]),
      .p2_button_3(key2_s[6]),
      .p2_button_4(key2_s[7]),
      .p2_button_5(key2_s[8]),
      .p2_button_6(key2_s[9]),
      .p2_button_select(key2_s[14]),
      .p2_button_start(key2_s[15]),
      .p2_dpad_up(key2_s[0]),
      .p2_dpad_down(key2_s[1]),
      .p2_dpad_left(key2_s[2]),
      .p2_dpad_right(key2_s[3]),

      .p3_button_1(key3_s[4]),
      .p3_button_2(key3_s[5]),
      .p3_button_3(key3_s[6]),
      .p3_button_4(key3_s[7]),
      .p3_button_5(key3_s[8]),
      .p3_button_6(key3_s[9]),
      .p3_button_select(key3_s[14]),
      .p3_button_start(key3_s[15]),
      .p3_dpad_up(key3_s[0]),
      .p3_dpad_down(key3_s[1]),
      .p3_dpad_left(key3_s[2]),
      .p3_dpad_right(key3_s[3]),

      .p4_button_1(key4_s[4]),
      .p4_button_2(key4_s[5]),
      .p4_button_3(key4_s[6]),
      .p4_button_4(key4_s[7]),
      .p4_button_5(key4_s[8]),
      .p4_button_6(key4_s[9]),
      .p4_button_select(key4_s[14]),
      .p4_button_start(key4_s[15]),
      .p4_dpad_up(key4_s[0]),
      .p4_dpad_down(key4_s[1]),
      .p4_dpad_left(key4_s[2]),
      .p4_dpad_right(key4_s[3]),

      // Settings
      .turbo_tap_enable(turbo_tap_enable_s),
      .button6_enable(button6_enable_s),
      .button1_turbo_speed(button1_turbo_speed_s),
      .button2_turbo_speed(button2_turbo_speed_s),

      .overscan_enable(overscan_enable_s),
      .extra_sprites_enable(extra_sprites_enable_s),
      .raw_rgb_enable(raw_rgb_enable_s),
      .composite_blend(composite_blend_s),

      .mb128_enable(mb128_enable_s),
      .skip_run_enable(skip_run_enable_s),

      .cd_audio_boost(cd_audio_boost_s),
      .adpcm_audio_boost(adpcm_audio_boost_s),
      .master_audio_boost(master_audio_boost_s),

      // Data in
      .ioctl_wr(ioctl_wr),
      .ioctl_addr(ioctl_addr),
      .ioctl_dout(ioctl_dout),
      .cart_download(ioctl_download_s),
      .hucard_download(hucard_download_s),
      .hucard(hucard_s),

      // Data out
      .sd_wr(sd_wr),
      .sd_rd(sd_rd),
      .sd_buff_addr(sd_buff_addr[8:1]),
      .sd_lba(sd_buff_addr[24:9]),
      .sd_buff_dout(sd_buff_dout),
      .sd_buff_din(sd_buff_din),
      .save_download(save_download_s),

      // SDRAM
      .dram_a						(dram_a),
      .dram_ba						(dram_ba),
      .dram_dq						(dram_dq),
      .dram_dqm					(dram_dqm),
      .dram_clk					(dram_clk),
      .dram_cke					(dram_cke),
      .dram_ras_n					(dram_ras_n),
      .dram_cas_n					(dram_cas_n),
      .dram_we_n					(dram_we_n),

      .cram0_a						(cram0_a),
      .cram0_dq					(cram0_dq),
      .cram0_clk					(cram0_clk),
      .cram0_adv_n				(cram0_adv_n),
      .cram0_cre					(cram0_cre),
      .cram0_ce0_n				(cram0_ce0_n),
      .cram0_ce1_n				(cram0_ce1_n),
      .cram0_oe_n					(cram0_oe_n),
      .cram0_we_n					(cram0_we_n),
      .cram0_ub_n					(cram0_ub_n),
      .cram0_lb_n					(cram0_lb_n),
      .cram1_a						(cram1_a),
      .cram1_dq					(cram1_dq),
      .cram1_clk					(cram1_clk),
      .cram1_adv_n				(cram1_adv_n),
      .cram1_cre					(cram1_cre),
      .cram1_ce0_n				(cram1_ce0_n),
      .cram1_ce1_n				(cram1_ce1_n),
      .cram1_oe_n					(cram1_oe_n),
      .cram1_we_n					(cram1_we_n),
      .cram1_ub_n					(cram1_ub_n),
      .cram1_lb_n					(cram1_lb_n),

      .psram_ready				(),
      .psram_mem_ok				(),
      .psram_status				(psram_status),
		

      .ce_pix 						(ce_pix),
      .hblank 						(h_blank),
      .vblank 						(v_blank),
      .hsync  						(video_hs_core),
      .vsync  						(video_vs_core),
      .video_r						(vid_rgb_core[23:16]),
      .video_g						(vid_rgb_core[15:8]),
      .video_b						(vid_rgb_core[7:0]),

      .border						(border),

      .audio_l						(audio_l),
      .audio_r						(audio_r),
		.EXT_BUS						(EXT_BUS),

		// save states, through state_bridge.sv
		.SS_SAVE						(ss_save),
		.SS_LOAD						(ss_load),
		.SS_MENU						(ss_menu),
		.SS_CMD_NEW					(ss_cmd_new),
		.SS_CMD						(ss_cmd),
		.SS_GO						(ss_go),
		.SS_STATUS					(ss_status),
		.SS_ADDR						(ss_addr),
		.SS_RD						(ss_rd),
		.SS_DO						(ss_do),
		.SS_WR						(ss_wr),
		.SS_DI						(ss_di),
		.SS_CARD_SIZE				(ss_card_size),
		.SS_CARD_SUM				(ss_card_sum),
		.SS_HU_SIZE					(ss_hu_size),
		.SS_HU_SUM					(ss_hu_sum),
		.SS_WORDS					(ss_words),
		.SS_DRV_PARK				(ss_drv_park),
		.SS_DRV_IN					(ss_drv_in),
		.SS_DRV_LOAD				(ss_drv_load),
		.SS_REFUSED					(ss_refused),
		.SS_MB128_ON				(ss_set_mb128),
		.SS_AC_ON					(ss_set_ac),
		.SS_DRV_PARKED				(ss_drv_parked_s),
		.SS_DRV_RESTORED			(ss_drv_restored_s)
  );
  
  
	 

  ////////////////////////////////////////////////////////////////////////////////////////

  // Video
  wire ce_pix;
  wire h_blank;
  wire v_blank;
  wire video_hs_core;
  wire video_vs_core;
  wire [23:0] vid_rgb_core;
  
  
  wire video_hs_wire;
  wire video_vs_wire;
  wire video_de_wire;
  wire [23:0] video_rgb_wire;

  assign video_rgb_clock = clk_sys_42_95;
  assign video_rgb_clock_90 = clk_vid_42_95_90deg;

  assign video_skip = 0;

  linebuffer linebuffer (
      .clk_vid(clk_sys_42_95),

      .vsync_in(video_vs_core),
      .hsync_in(video_hs_core),

      .ce_pix(ce_pix),
      .disable_pix(border),
      .rgb_in(anz_pocket_off ? 24'd0 : vid_rgb_core),

      .vsync_out(video_vs_wire),
      .hsync_out(video_hs_wire),
		.slot		(CORE_OUTPUT[10:8]),
      .de(video_de_wire),
      .rgb_out(video_rgb_wire)
  );
  
  // The Analogizer: the console's picture as the line buffer gets it (black behind a
  // save state's load and Skip the Run screen's title, no OSD) out of the cartridge
  // slot, and SNAC controllers in (above). The Pocket's own screen is black too when
  // analogizer.bin asks (anz_pocket_off). pocket_analogizer.sv says how it is set.

  pocket_analogizer analogizer (
      .clk_74a(clk_74a),
      .bridge_wr(bridge_wr),
      .bridge_addr(bridge_addr),
      .bridge_wr_data(bridge_wr_data),

      .clk_sys(clk_sys_42_95),
      .ce_pix(ce_pix),
      .hs(video_hs_core),
      .vs(video_vs_core),
      .hblank(h_blank),
      .vblank(v_blank),
      .r(vid_rgb_core[23:16]),
      .g(vid_rgb_core[15:8]),
      .b(vid_rgb_core[7:0]),
      .pocket_off(anz_pocket_off),

      .cont1_key(cont1_key_s),
      .cont2_key(cont2_key_s),
      .cont3_key(cont3_key_s),
      .cont4_key(cont4_key_s),
      .key1(key1_s),
      .key2(key2_s),
      .key3(key3_s),
      .key4(key4_s),

      .uart_tx(TXDATA),
      .uart_rx(RXDATA),

      .cart_tran_bank2(cart_tran_bank2),
      .cart_tran_bank2_dir(cart_tran_bank2_dir),
      .cart_tran_bank3(cart_tran_bank3),
      .cart_tran_bank3_dir(cart_tran_bank3_dir),
      .cart_tran_bank1(cart_tran_bank1),
      .cart_tran_bank1_dir(cart_tran_bank1_dir),
      .cart_tran_bank0(cart_tran_bank0),
      .cart_tran_bank0_dir(cart_tran_bank0_dir),
      .cart_tran_pin30(cart_tran_pin30),
      .cart_tran_pin30_dir(cart_tran_pin30_dir),
      .cart_pin30_pwroff_reset(cart_pin30_pwroff_reset),
      .cart_tran_pin31(cart_tran_pin31),
      .cart_tran_pin31_dir(cart_tran_pin31_dir)
  );

  osd osd (
	.clk_sys		(clk_sys_42_95),
	.io_osd		(EXT_BUS[35]),
	.io_strobe	(EXT_BUS[33]),
	.io_din		(EXT_BUS[31:16]),

	.clk_video	(clk_sys_42_95),
	.din			(video_rgb_wire),

	.de_in		(video_de_wire),
	.vs_in		(video_vs_wire),
	.hs_in		(video_hs_wire),
	
	.dout			(video_rgb),
	.de_out		(video_de),
	.vs_out		(video_vs),
	.hs_out		(video_hs)
  
  );

  ///////////////////////////////////////////////

  sound_i2s #(
      .CHANNEL_WIDTH(16),
      .SIGNED_INPUT (1)
  ) sound_i2s (
      .clk_74a  (clk_74a),
      .clk_audio(clk_sys_42_95),

      .audio_l(audio_l),
      .audio_r(audio_r),

      .audio_mclk(audio_mclk),
      .audio_lrck(audio_lrck),
      .audio_dac (audio_dac)
  );

  ///////////////////////////////////////////////


  wire clk_mem_85_91;
  wire clk_sys_42_95;

  // which loader wrote last, in the loaders' own clock (ioctl_dout above)
  always @(posedge clk_mem_85_91) begin
    if (ioctl_wr_h) ioctl_sel_h <= 1;
    else if (ioctl_wr_c) ioctl_sel_h <= 0;
  end
  wire clk_vid_42_95_90deg;

  wire pll_core_locked;

  mf_pllbase mp1 (
      .refclk(clk_74a),
      .rst   (0),

      .outclk_0(clk_mem_85_91),
      .outclk_1(clk_sys_42_95),
      .outclk_2(clk_vid_42_95_90deg),

      .locked(pll_core_locked)
  );

  synch_3 pll_locked_sync (pll_core_locked, pll_core_locked_s, clk_74a);

endmodule

// The system card's load. The Pocket looks for a slot's file by its one `filename`
// (it was seen to pass over `alternate_filenames`), so each of the five system cards has
// a slot in the core's own folder (1, 5 to 8), all to the same address. The best slot
// loaded wins whatever order the Pocket loads them in, data.json's order, 3.0 Japanese
// first. A slot is taken only while none better has been seen (a worse one later is
// dropped, as main.sv writes nothing while no load is up), and when one system card's load
// follows another's the load drops for 8 clocks of 74 MHz (five of main.sv's 43 MHz), so
// main.sv's write address and state_engine.sv's size and sum start again at its rise. The
// firmware reads the same slot for the card's region (app/pcecd.cpp's bios_slot, the same
// order). Common's slots (4, 9 to 12) were taken out for 1.2.4: Pupdate fills every slot
// that names a file, so they put a second copy of each card in common, and the firmware
// reads common's itself when none of these is loaded (CORE_OUTPUT[6], above).
module syscard_slots (
    input  wire        clk,
    input  wire [15:0] wr_id,
    input  wire [15:0] rd_id,
    output reg         download = 0
);
  function [3:0] rank(input [15:0] id);	// 1 the best, 0 not a system card's slot
    case (id)
      16'd1:  rank = 4'd1;
      16'd5:  rank = 4'd2;
      16'd6:  rank = 4'd3;
      16'd7:  rank = 4'd4;
      16'd8:  rank = 4'd5;
      default: rank = 4'd0;
    endcase
  endfunction

  reg [15:0] last_sys = 0;	// the last system card's slot requested
  reg  [3:0] best = 4'd15;	// the best rank taken
  reg  [3:0] gap = 0;
  wire [3:0] r = rank(wr_id);
  wire       take = r != 0 && r <= best;
  wire       handover = take && last_sys != 0 && wr_id != last_sys;

  always @(posedge clk) begin
    if (r != 0) last_sys <= wr_id;
    if (take) best <= r;
    if (handover) gap <= 4'd8;
    else if (gap != 0) gap <= gap - 4'd1;
    download <= (take && gap == 0 && !handover) || rd_id == 16'd1;
  end
endmodule
