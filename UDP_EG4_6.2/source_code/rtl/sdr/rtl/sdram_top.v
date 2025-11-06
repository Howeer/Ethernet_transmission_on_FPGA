`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: anlgoic
// Author: 	xg 
// description:  top module
//////////////////////////////////////////////////////////////////////////////////

`define DEBUG

`include "../include/global_def.v"

module sdram_top(
    input                                    SYS_CLK                 ,
    input                                    rst_n                   ,
    input                                    sd_clk                  ,
    output                                   sdr_clk                 ,
    output                                   LED                     ,
    output                                   Sdr_init_done           ,
    output                                   wr_done                 ,
    input                                    sdr_data_valid          ,
    input              [  23: 0]             sdr_data                ,
    output                                   Sdr_rd_en               ,
    output             [`DATA_WIDTH-1: 0]    Sdr_rd_dout             ,
    input                                    full_flag               ,
    output                                   full_flag_sdr  ,
    input           [11:0]                   udp_wrusedw,
    
    
    //frame_read_write信号
    
    output               frame_start_pulse,
    
     input               sw2                             ,
     input               video_clk                       ,
     input               video_read_req                  ,
     input               cam_pclk                        ,
     input               cam_write_req                   ,
     input               cam_write_en                    ,
     input       [`DATA_WIDTH-1: 0] cam_write_data                  ,
     input                video_read_en                  ,    


      output                video_read_req_ack             ,       
      output     [`DATA_WIDTH-1: 0]  video_read_data                ,        
      output                cam_write_req_ack                  
       
    );



wire                                lock,local_clk,Clk,Clk_sft,Rst/*synthesis syn_keep=1 */;

//`ifndef SIMULATION
//wire                                SDRAM_CLK                   ;
//wire                                SDR_RAS                     ;
//wire                                SDR_CAS                     ;
//wire                                SDR_WE                      ;
//wire               [`BA_WIDTH-1: 0]            SDR_BA                      ;
//wire               [`ROW_WIDTH-1: 0]           SDR_ADDR                    ;
//wire               [`DATA_WIDTH-1: 0]          SDR_DQ                      ;
//wire               [`DM_WIDTH-1: 0]            SDR_DM                      ;
//`endif

wire                                    Sdr_init_ref_vld            ;//synthesis keep




//app输出信号
wire                                    App_wr_en_app               ;//synthesis keep
wire               [`ADDR_WIDTH-1: 0]   App_wr_addr_app           ;//synthesis keep
wire               [`DM_WIDTH-1: 0]     App_wr_dm_app               ;
wire               [`DATA_WIDTH-1: 0]   App_wr_din_app            ;//synthesis keep
wire                                    App_rd_en_app               ;//synthesis keep
wire               [`ADDR_WIDTH-1: 0]   App_rd_addr_app           ;//synthesis keep
//frame输出信号
wire                                    App_wr_en_frame             ;
wire               [`ADDR_WIDTH-1: 0]   App_wr_addr_frame         ;
wire               [`DM_WIDTH-1: 0]     App_wr_dm_frame             ;
wire               [`DATA_WIDTH-1: 0]   App_wr_din_frame          ;
wire                                    App_rd_en_frame             ;
wire               [`ADDR_WIDTH-1: 0]   App_rd_addr_frame         ;
//选择后的输出信号
wire                                    App_wr_en                   ;//synthesis keep
wire               [`ADDR_WIDTH-1: 0]   App_wr_addr                 ;//synthesis keep
wire               [`DM_WIDTH-1: 0]     App_wr_dm                   ;
wire               [`DATA_WIDTH-1: 0]   App_wr_din                  ;//synthesis keep
wire                                    App_rd_en                   ;//synthesis keep
wire               [`ADDR_WIDTH-1: 0]   App_rd_addr                 ;//synthesis keep

wire                                            Check_ok                    ;//synthesis keep


assign                                       LED = Check_ok;

clk_pll u0_clk(
    .refclk                             (SYS_CLK                   ),
    .reset                              (1'b0                      ),
    .extlock                            (lock                      ),
    .clk0_out                           (local_clk                 ),
    .clk1_out                           (Clk                       ),
    .clk2_out                           (Clk_sft                   ) 
        );
        
    assign                              sdr_clk                     = Clk;
    assign                              Rst_n                       = rst_n & lock;
wire                                    Sdr_busy                                  ;

//wire                                    wr_done                                   ;


app_wrrd u1_app_wrrd(
    .clk                                (Clk                       ),
    .sd_clk                             (SYS_CLK                   ),
    .rst_n                              (Rst_n                     ),
    .full_flag_net                      (full_flag                 ),
    .Sdr_init_done                      (Sdr_init_done             ),
    .Sdr_init_ref_vld                   (Sdr_init_ref_vld          ),
    .sdr_data_valid                     (sdr_data_valid            ),
    .sdr_data                           (sdr_data                  ),
    .App_wr_en                          (App_wr_en_app             ),
    .App_wr_addr                        (App_wr_addr_app           ),
    .App_wr_dm                          (App_wr_dm_app             ),
    .App_wr_din                         (App_wr_din_app            ),
    .wr_done                            (wr_done                   ),
    .App_rd_en                          (App_rd_en_app             ),
    .App_rd_addr                        (App_rd_addr_app           ),
    .Sdr_rd_en                          (Sdr_rd_en                 ),
    .Sdr_rd_dout                        (Sdr_rd_dout               ),
    .Sdr_busy                           (Sdr_busy                  ),
    .full_flag                          (full_flag_sdr             ),
    .udp_wrusedw                        (udp_wrusedw)
		// .Check_ok(Check_ok)
    );



//video frame data read-write control
frame_read_write frame_read_write_m0(
    .mem_clk					(Clk                  ),
    .rst						(~Rst_n               ),
    .Sdr_init_done				(Sdr_init_done        ),
    .Sdr_init_ref_vld			(Sdr_init_ref_vld     ),
    .Sdr_busy					(Sdr_busy             ),
    
    .App_rd_en					(App_rd_en_frame      ),
    .App_rd_addr				(App_rd_addr_frame    ),
    .Sdr_rd_en					(Sdr_rd_en            ),
    .Sdr_rd_dout				(Sdr_rd_dout          ),
    
    .udp_wrusedw                (udp_wrusedw),
    .read_clk                   (video_clk            ),
//	.read_req                   (video_read_req       ),
//	.read_req_ack               (video_read_req_ack   ),
	.read_finish                (                     ),
	.read_addr_0                (24'd0                ), //first frame base address is 0
	.read_addr_1                (24'd0                ),
	.read_addr_2                (24'd0                ),
	.read_addr_3                (24'd0                ),
	.read_addr_index            (2'd0                 ), //use only read_addr_0
	.read_len                   (24'd307200           ), //frame size//24'd786432
//	.read_en                    (video_read_en        ),
	.read_data                  (video_read_data      ),
    
    
    
    
    .frame_start_pulse          (frame_start_pulse    ),
    
    
    .App_wr_en					(App_wr_en_frame      ),
    .App_wr_addr				(App_wr_addr_frame    ),
    .App_wr_din					(App_wr_din_frame     ),
    .App_wr_dm					(App_wr_dm_frame      ),
    
    .write_clk                  (cam_pclk             ),
	.write_req                  (cam_write_req        ),
	.write_req_ack              (cam_write_req_ack    ),
	.write_finish               (                     ),
	.write_addr_0               (24'd0                ),
	.write_addr_1               (24'd0                ),
	.write_addr_2               (24'd0                ),
	.write_addr_3               (24'd0                ),
	.write_addr_index           (2'd0                 ), //use only write_addr_0
	.write_len                  (24'd307200           ), //frame size
	.write_en                   (cam_write_en         ),
	.write_data                 (cam_write_data       )
);

// 信号选择逻辑 - 根据sel_frame_mode选择信号��
assign App_wr_en = sw2 ? App_wr_en_frame : App_wr_en_app;
assign App_wr_addr = sw2 ? App_wr_addr_frame : App_wr_addr_app;
assign App_wr_dm = sw2 ? App_wr_dm_frame : App_wr_dm_app;
assign App_wr_din = sw2 ? App_wr_din_frame : App_wr_din_app;

assign App_rd_en = sw2 ? App_rd_en_frame : App_rd_en_app;
assign App_rd_addr = sw2 ? App_rd_addr_frame : App_rd_addr_app;


sdram U3
(
.Clk				(Clk                ),
.Clk_sft			(Clk_sft            ),
.Rst				(!Rst_n             ),

.Sdr_init_done		(Sdr_init_done      ),
.Sdr_init_ref_vld	(Sdr_init_ref_vld   ),
.Sdr_busy			(Sdr_busy           ),

.App_wr_en			(App_wr_en          ),
.App_wr_addr		(App_wr_addr        ),  	
.App_wr_dm			(App_wr_dm          ),
.App_wr_din			(App_wr_din         ),

.App_rd_en			(App_rd_en          ),//data_req
.App_rd_addr		(App_rd_addr        ),
.Sdr_rd_en			(Sdr_rd_en          ),//data_valid
.Sdr_rd_dout		(Sdr_rd_dout        )
);


endmodule

