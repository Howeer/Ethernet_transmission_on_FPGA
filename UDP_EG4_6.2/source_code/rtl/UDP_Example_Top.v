    `define UDP_LOOP_BACK
  `define DEBUG_UDP
module UDP_Example_Top(
        input               key1,                   //系统复位，重新接��发��数��
        input               key2,                   //HDMI屏幕复位，屏幕清空（变白��
        input               clk_50, 
        
        input               sw_mode,                //sw_mode=1则板子开始发送数��
        input               sw1,
        input               sw2,
        
        input               key4,
        
        
        input               phy1_rgmii_rx_clk,
        input               phy1_rgmii_rx_ctl,
        input [3:0]         phy1_rgmii_rx_data,
        
        input  sd_reset_rd,
        input  sd_miso , 
        output sd_clk  , 
        output sd_cs   , 
        output sd_mosi ,   
                                
        output wire         phy1_rgmii_tx_clk,
        output wire         phy1_rgmii_tx_ctl,
        output wire [3:0]   phy1_rgmii_tx_data,
        
        output [3:0]        led_data,
        output [15:0]       dled,
        
        //摄像头接��
        input                 cam_pclk     ,  //cmos 数据像素时钟
        input                 cam_vsync    ,  //cmos 场同步信��
        input                 cam_href     ,  //cmos 行同步信��
        input   [7:0]         cam_data     ,  //cmos 数据
        output                cam_rst_n    ,  //cmos 复位信号，低电平有效
        output                cam_pwdn     ,  //电源休眠模式选择 0：正常模��1：电源休眠模��
        output                cam_scl      ,  //cmos SCCB_SCL��
        inout                 cam_sda      ,  //cmos SCCB_SDA��    
    
        output			HDMI_CLK_P_1,
	    output			HDMI_D2_P_1,
	    output			HDMI_D1_P_1,
	    output			HDMI_D0_P_1,
        
        output			HDMI_CLK_P,
	    output			HDMI_D2_P,
	    output			HDMI_D1_P,
	    output			HDMI_D0_P
);
parameter  DEVICE             = "EG4";//"PH1","EG4"
parameter  LOCAL_UDP_PORT_NUM = 16'h0001;       
parameter  LOCAL_IP_ADDRESS   = 32'hc0a8f001;       
parameter  LOCAL_MAC_ADDRESS  = 48'h0123456789ab;
parameter  DST_UDP_PORT_NUM   = 16'h0002;       
parameter  DST_IP_ADDRESS     = 32'hc0a8f002;
wire [3:0]        led;
wire         app_rx_data_valid; 
wire [7:0]   app_rx_data;       
wire [15:0]  app_rx_data_length;
wire [15:0]  app_rx_port_num;

wire         udp_tx_ready;
wire         app_tx_ack;
wire         app_tx_data_request;
wire         app_tx_data_valid; 
wire [7:0]   app_tx_data;       
wire  [15:0] udp_data_length;

wire  [7:0]  tpg_data           ;
wire         tpg_data_valid     ;
wire  [15:0] tpg_data_udp_length;

//temac signals
wire        tx_stop;
wire [7:0]  tx_ifg_val;
wire        pause_req;
wire [15:0] pause_val;
wire [47:0] pause_source_addr;
wire [47:0] unicast_address;
wire [19:0] mac_cfg_vector;  

wire        temac_tx_ready;
wire        temac_tx_valid;
wire [7:0]  temac_tx_data; 
wire        temac_tx_sof;
wire        temac_tx_eof;
            
wire        temac_rx_ready;
wire        temac_rx_valid;
wire [7:0]  temac_rx_data; 
wire        temac_rx_sof;
wire        temac_rx_eof;

wire        rx_correct_frame;//synthesis keep
wire        rx_error_frame;//synthesis keep
wire [1:0]  TRI_speed;

assign TRI_speed = 2'b10;//千兆2'b10 百兆2'b01 十兆2'b00

wire        rx_clk_int; 
wire        rx_clk_en_int;
wire        tx_clk_int; 
wire        tx_clk_en_int;

wire        temac_clk;//synthesis keep
wire        udp_clk;  //synthesis keep
wire        temac_clk90;
wire        clk_125_out;
wire        clk_12_5_out;
wire        clk_1_25_out;
wire        rx_valid;  //synthesis keep
wire [7:0]  rx_data;   //synthesis keep 
wire [7:0]  tx_data;    
wire        tx_valid;   
wire        tx_rdy;         
wire        tx_collision;   
wire        tx_retransmit;

wire        reset,reset_reg;
wire        clk_25_out;
reg [7:0]   phy_reset_cnt='d0;
reg [7:0]   soft_reset_cnt=8'hff;

//--------------------------------------------------------------------------------------------------
//以太网传输图片数��
//--------------------------------------------------------------------------------------------------
reg sys_rst_n_1,sys_rst_n_2;
wire locked;
assign  reset = ~key1 || reset_reg || (soft_reset_cnt != 'd0);
wire clk_50m ,clk_50m_180deg;

wire abcdsfg ;//synthesis keep = 1
assign abcdsfg = 1;
wire clk_sample;//synthesis keep = 1


pll_50 u_pll_50(
  .refclk (clk_50)   ,
  .reset  (!sys_rst_n_2)   ,
  .extlock(locked)  ,
  .clk0_out  (clk_50m),
  .clk1_out  (clk_50m_180deg),
  .clk2_out  (clk_sample)
);

always @(posedge clk_50 or negedge key1)           
    begin                                        
        if(!key1)  begin
            sys_rst_n_1 <= 1'b0;
            sys_rst_n_2 <= 1'b0;
        end                             
                                                   
        else begin
            sys_rst_n_1 <= key1;
            sys_rst_n_2 <= sys_rst_n_1;
        end                                                                 
     end           
                                    
wire rst_n /* synthesis syn_keep=1 */;
assign  rst_n = sys_rst_n_2 ;    

wire sd_rd_start_en;
wire [31:0] sd_rd_sec_addr ;
wire sd_rd_busy;
wire sd_rd_val_en ,sd_init_done/* synthesis syn_keep=1 */;
wire [15:0] sd_rd_val_data;
wire sdr_wr_en;//synthesis keep 
wire [31:0]sdr_wr_data;//synthesis keep 


//SD卡顶层控制模��
sd_ctrl_top t1_sd_ctrl_top(
    .clk_ref                (clk_50m),
    .clk_ref_180deg         (clk_50m_180deg),
    .rst_n                  (rst_n),

    .sd_miso                (sd_miso),
    .sd_clk                 (sd_clk),
    .sd_cs                  (sd_cs),
    .sd_mosi                (sd_mosi),

    .rd_start_en            (sd_rd_start_en),
    .rd_sec_addr            (sd_rd_sec_addr),
    .rd_busy                (sd_rd_busy),
    .rd_val_en              (sd_rd_val_en),
    .rd_val_data            (sd_rd_val_data),    
    
    .sd_init_done           (sd_init_done)
    );  


    reg sd_reset_rd_d0,sd_reset_rd_d1;
    always @(posedge clk_50 or negedge rst_n)           
        begin                                        
            if(!rst_n)    begin
            sd_reset_rd_d0<=1'b0;
            sd_reset_rd_d1<=1'b0;           
            end                                                                  
            else  begin
            sd_reset_rd_d0<=sd_reset_rd;
            sd_reset_rd_d1<=sd_reset_rd_d0;  
            end                                   
        end      

    wire sd_reset_rd_flag;
    assign   sd_reset_rd_flag =( {sd_reset_rd_d0,sd_reset_rd_d1}  ==   2'b10 )   ?  1'b0 :1'b1;    

                                                      
wire Sdr_init_done/* synthesis syn_keep=1 */;
//读取SD卡图��
wire full_flag_sdr;
sd_read_photo t2_sd_read_photo(
    .clk                   (clk_50m),
    //系统初始化完成之��再开始从SD卡中读取图片
    .rst_n                 (rst_n & Sdr_init_done & sd_init_done & sd_reset_rd_flag ), 
    .ddr_max_addr          (24'd307200),       
    .sd_sec_num            (16'd1801), 
    .rd_busy               (sd_rd_busy),
    .sd_rd_val_en          (sd_rd_val_en),
    .sd_rd_val_data        (sd_rd_val_data),
    .rd_start_en           (sd_rd_start_en),
    .rd_sec_addr           (sd_rd_sec_addr),
    .sdr_wr_en             (sdr_wr_en  ),
    .sdr_wr_data           (sdr_wr_data),
    .full_flag_sdr(full_flag_sdr)
    );     

wire Sdr_rd_en            ;//synthesis keep
wire [31:0] Sdr_rd_dout   ;//synthesis keep
wire sdr_clk;

wire  [11:0] udp_wrusedw;//synthesis keep

wire Sdr_init_ref_vld;
wire Sdr_busy;
wire App_wr_en;
wire App_wr_addr;
wire App_wr_dm;
wire App_wr_din;
wire App_rd_en;
wire App_rd_addr;
wire ext_mem_clk;
wire ext_mem_clk_sft;



//------------------------------------------------------------------------------------------------
//摄像头参��
//--------------------------------------------------------------------------------------------------
wire Sdr_init_done_1;
wire Sdr_init_ref_vld_1;
wire Sdr_busy_1;


wire App_rd_en_1;
wire [ADDR_BITS-1:0] App_rd_addr_1;
wire Sdr_rd_en_1;
wire [MEM_DATA_BITS - 1 : 0]Sdr_rd_dout_1;



wire App_wr_en_1;
wire [ADDR_BITS-1:0] App_wr_addr_1;
wire [MEM_DATA_BITS - 1 : 0]App_wr_din_1;
wire [3:0] App_wr_dm_1;




parameter MEM_DATA_BITS         = 32  ;            //external memory user interface data width
parameter ADDR_BITS             = 21  ;            //external memory user interface address width
parameter BUSRT_BITS            = 10  ;            //external memory user interface burst width


parameter  V_CMOS_DISP = 11'd480;                  //CMOS分辨��-��
parameter  H_CMOS_DISP = 11'd640;                 //CMOS分辨��-��
parameter  TOTAL_H_PIXEL = H_CMOS_DISP + 12'd1216; //CMOS分辨��-��
parameter  TOTAL_V_PIXEL = V_CMOS_DISP + 12'd504;    										


wire    vga_out_de;
wire                            read_req;
wire                            read_req_ack;
wire                            read_en;
wire                            write_en;
wire                            write_req;
wire                            write_req_ack;
wire                            sd_card_clk;       //SD card controller clock
//wire                            ext_mem_clk;       //external memory clock
//wire                            ext_mem_clk_sft;

wire                            video_clk;         //video pixel clock
wire							hdmi_5x_clk;
wire                            hs;
wire                            vs;
wire 							de;
wire[23:0]                      vout_data;
//wire[3:0]                       state_code;
//wire[6:0]                       seg_data_0;


wire									  write_clk;
wire									  read_clk;

wire                            video_read_req;
wire                            video_read_req_ack;
wire                            video_read_en;
wire[31:0]                      video_read_data;
wire                            cam_write_en;
wire[31:0]                      cam_write_data;
wire                            cam_write_req;
wire                            cam_write_req_ack;



wire cmos_frame_vsync;
wire cmos_frame_href;
wire cmos_frame_valid;
wire [15:0] cmos_wr_data;

assign vga_out_hs = hs;
assign vga_out_vs = vs;
assign vga_out_de = de;
assign vga_data = {vout_data[23:20],vout_data[15:12],vout_data[7:4]};

assign sdram_clk = ext_mem_clk;
//generate SD card controller clock and  SDRAM controller clock


wire frame_start_pulse;

sdram_top t3_sdram (
    .SYS_CLK                            (clk_50m                   ),
    .sdr_data_valid                     (sdr_wr_en                 ),
    .sdr_data                           (sdr_wr_data               ),
    .rst_n                              (rst_n & sd_reset_rd_flag  ),
    .sdr_clk							(sdr_clk),
    .Sdr_rd_en                          (Sdr_rd_en                 ),  
    .Sdr_rd_dout                        (Sdr_rd_dout               ) , 
    .Sdr_init_done                      (Sdr_init_done             ) ,
    .full_flag							(full_flag),
    .full_flag_sdr                      (full_flag_sdr),
    .udp_wrusedw                        (udp_wrusedw),
     
     .sw2                  (sw2),
     .video_clk            (video_clk),
     .video_read_req       (video_read_req),
     .cam_pclk             (cam_pclk),
     .cam_write_req        (cam_write_req),
     .cam_write_en         (cam_write_en),
     .cam_write_data       ({8'd0,proc_pixel_out}),
                      
     .frame_start_pulse     (frame_start_pulse),                 
     .video_read_req_ack    (video_read_req_ack),
     .video_read_en         (video_read_en),
     .video_read_data       (video_read_data),
     .cam_write_req_ack     (cam_write_req_ack)
     
    );
    

video_pll video_pll_m0(
	.refclk                     (clk_50),
	.clk0_out                   (video_clk),
    .clk1_out					(hdmi_5x_clk),
    .clk2_out					(ext_mem_clk),
    .clk3_out					(ext_mem_clk_sft),
    .reset						(1'b0)
	);

//ov5640 驱动
ov5640_dri u_ov5640_dri(
    .clk               (clk_50),
    .rst_n             (rst_n),

    .cam_pclk          (cam_pclk ),
    .cam_vsync         (cam_vsync),
    .cam_href          (cam_href ),
    .cam_data          (cam_data ),
    .cam_rst_n         (cam_rst_n),
    .cam_pwdn          (cam_pwdn ),
    .cam_scl           (cam_scl  ),
    .cam_sda           (cam_sda  ),
 
    .capture_start     (Sdr_init_done),
    .cmos_h_pixel      (H_CMOS_DISP),
    .cmos_v_pixel      (V_CMOS_DISP),
    .total_h_pixel     (TOTAL_H_PIXEL),
    .total_v_pixel     (TOTAL_V_PIXEL),
    .cmos_frame_vsync  (cmos_frame_vsync),
    .cmos_frame_href   (cmos_frame_href),
    .cmos_frame_valid  (cmos_frame_valid),
    .cmos_frame_data   (cmos_wr_data)
    );   

ov5640_delay u_ov5640_delay(
    .clk               (cam_pclk),
    .rst_n             (rst_n),
    .cmos_frame_vsync  (cmos_frame_vsync),
    .cmos_frame_href   (cmos_frame_href),
    .cmos_frame_valid  (cmos_frame_valid),
    .cmos_wr_data   (cmos_wr_data),
    
    .cam_write_req(cam_write_req),
    .cam_write_req_ack(cam_write_req_ack),
    .cam_write_en(cam_write_en),
    .cam_write_data(cam_write_data)
);

reg [2:0]  key_choose;
wire [23:0] proc_pixel_out;

reg key4_r;
wire key_pos;

always @(posedge cam_pclk or negedge rst_n) begin
    if(!rst_n)
        key4_r <= 1'b0;
    else
        key4_r <= key4;
end  

assign key4_pos = key4 & ~key4_r;  // 上升沿检测

// 按键选择模式
always @(posedge cam_pclk or negedge rst_n) begin
    if(!rst_n)
        key_choose <= 3'd0;
    else if(key4_pos) begin
        if(key_choose == 3'd5)
            key_choose <= 3'd0;
        else
            key_choose <= key_choose + 3'd1;
    end
end

image_pro u_image_pro(
    .i_clk(cam_pclk),
    .i_rst_n(rst_n),
    .key_choose(key_choose),
    .i_data(cam_write_data[23:0]),
    .o_data(proc_pixel_out)
);

//
wire hs_0;
wire vs_0;
wire de_0;
video_timing_data video_timing_data_m0
(
	.video_clk                  (video_clk                ),
	.rst                        (~rst_n    ),
	.read_req                   (video_read_req           ),
	.read_req_ack               (video_read_req_ack       ),
	//.read_en                    (video_read_en            ),
	//.read_data                  (video_read_data          ),
	.hs                         (hs_0                       ),
	.vs                         (vs_0                       ),
	.de                         (de_0                       )

	//.vout_data                  (vout_data                )
);


video_delay video_delay_m0
(
    .video_clk                  (video_clk                ),
	.rst                        (~rst_n),
    .read_en					(video_read_en),
    .read_data					(video_read_data[31:8]),
    .hs                         (hs_0                     ),
	.vs                         (vs_0                     ),
	.de                         (de_0                     ),
	.hs_r                       (hs                       ),
	.vs_r                       (vs                       ),
	.de_r                       (de                       ),
	.vout_data					(vout_data)
);




always @(posedge clk_25_out or negedge key1)
begin
    if(~key1)
        phy_reset_cnt<='d0;
    else if(phy_reset_cnt < 255)
        phy_reset_cnt<= phy_reset_cnt+1;
    else
        phy_reset_cnt<=phy_reset_cnt;
end

assign  reset = ~key1 || reset_reg || (soft_reset_cnt != 'd0);
assign  phy_reset = phy_reset_cnt[7];


always @(posedge udp_clk or negedge key1)
begin
    if(~key1)
        soft_reset_cnt<=8'hff;
    else if(soft_reset_cnt > 0)
        soft_reset_cnt<= soft_reset_cnt-1;
    else
        soft_reset_cnt<=soft_reset_cnt;
end


assign  tx_stop    = 1'b0;
assign  tx_ifg_val = 8'h00;
assign  pause_req  = 1'b0;
assign  pause_val  = 16'h0;
assign  pause_source_addr = 48'h5af1f2f3f4f5;
// assign  unicast_address   = 48'hab8967452301;
assign  unicast_address   = {   LOCAL_MAC_ADDRESS[7:0],
                                LOCAL_MAC_ADDRESS[15:8],
                                LOCAL_MAC_ADDRESS[23:16],
                                LOCAL_MAC_ADDRESS[31:24],
                                LOCAL_MAC_ADDRESS[39:32],
                                LOCAL_MAC_ADDRESS[47:40]
                            };


assign  mac_cfg_vector    = {1'b0,2'b00,TRI_speed,8'b00000010,7'b0000010}; //地址过滤模式、流控配置����度配置、接收器配置、发送器配置


//参数定义
reg [32:0] cnt0;
wire      end_cnt0;
wire      add_cnt0;
reg [7:0] cnt1;
wire      end_cnt1;
wire      add_cnt1;

//wire rst_n = key2;
//计数��
 always @(posedge udp_clk or negedge sys_rst_n_2)begin
     if(!sys_rst_n_2)begin
         cnt0 <= 0;
     end
     else if(add_cnt0)begin
         if(end_cnt0)
             cnt0 <= 0;
         else
             cnt0 <= cnt0 + 1;
     end
 end

 assign add_cnt0 = 1;
// assign end_cnt0 = add_cnt0 && cnt0== 33'd7500_000_000;
 assign end_cnt0 = add_cnt0 && 0;
 
 always @(posedge udp_clk or negedge rst_n)begin 
     if(!rst_n)begin
         cnt1 <= 0;
     end
     else if(add_cnt1)begin
         if(end_cnt1)
             cnt1 <= 0;
         else
             cnt1 <= cnt1 + 1;
     end
 end

 assign add_cnt1 = end_cnt0;
 assign end_cnt1 = add_cnt1 && cnt1== 15;  

reg [31:0]  input_local_ip_address;
reg         input_local_ip_address_valid;

always@(posedge udp_clk or posedge reset)
begin
    if(reset) 
    begin
        input_local_ip_address      <= LOCAL_IP_ADDRESS;
        input_local_ip_address_valid<= 1'b0;
    end
    else if(end_cnt0 == 1'b1)
    begin
        input_local_ip_address      <= {LOCAL_IP_ADDRESS[31:8],cnt1};
        input_local_ip_address_valid<= 1'b1;
    end
    else
    begin
        input_local_ip_address      <= input_local_ip_address;
        input_local_ip_address_valid<= 1'b1;
    end
end

assign led = ~input_local_ip_address[3:0];

reg [15:0] input_local_udp_port_num;
reg        input_local_udp_port_num_valid;

always@(posedge udp_clk or posedge reset)
begin
    if(reset) 
    begin
        input_local_udp_port_num      <= LOCAL_UDP_PORT_NUM;
        input_local_udp_port_num_valid<= 1'b0;
    end
    else
    begin
        input_local_udp_port_num      <= input_local_ip_address[3:0] + 3;
        input_local_udp_port_num_valid<= 1'b1;
    end
end

wire VGA_EN;
wire  dis_en;
wire [11:0] VGA_D;
// // app
app u1_app (
    .sys_clk                    (clk_25_out                ),
    .udp_rx_clk                 (udp_clk                ),
    .udp_tx_clk                 (udp_clk                ),
    .reset                      (key2                  ), 
    .app_rx_data_valid          (app_rx_data_valid      ), 
    .app_rx_data                (app_rx_data            ), 
    .app_rx_data_length         (app_rx_data_length     ), 
    .app_rx_port_num            (app_rx_port_num        ),
    .VGA_HSYNC	                (VGA_HSYNC              ),
	.VGA_VSYNC 	                (VGA_VSYNC              ),
	.VGA_D                      (VGA_D                  ),
    .rd_en                      (rd_en                  ),
    .VGA_EN                     (VGA_EN)
);      

    	wire [7:0]	VGA_R;
		wire [7:0]	VGA_G;
		wire [7:0]	VGA_B;

assign VGA_R = {VGA_D[11:8],4'b0};	
assign VGA_G = {VGA_D[7:4],4'b0};
assign VGA_B = {VGA_D[3:0],4'b0};


    hdmi_tx #(.FAMILY("EG4"))	//EF2、EF3、EG4、AL3、PH1

 u2_hdmi_tx
	(
		.PXLCLK_I(clk_25_out),
		.PXLCLK_5X_I(clk_125_out),

		.RST_N (rst_n),
		
		//VGA
		.VGA_HS (VGA_HSYNC ),
		.VGA_VS (VGA_VSYNC ),
		.VGA_DE (VGA_EN ),
		.VGA_RGB({VGA_R,VGA_G,VGA_B}),

		//HDMI
		.HDMI_CLK_P(HDMI_CLK_P),
		.HDMI_D2_P (HDMI_D2_P ),
		.HDMI_D1_P (HDMI_D1_P ),
		.HDMI_D0_P (HDMI_D0_P )	
		
	);  



  hdmi_tx #(.FAMILY("EG4"))	//EF2、EF3、EG4、AL3、PH1

 u3_hdmi_tx
	(
		.PXLCLK_I(video_clk),
		.PXLCLK_5X_I(hdmi_5x_clk),

		.RST_N (rst_n),
		
		//VGA
		.VGA_HS (hs ),
		.VGA_VS (vs ),
		.VGA_DE (de ),
		.VGA_RGB(vout_data),

		//HDMI
		.HDMI_CLK_P(HDMI_CLK_P_1),
		.HDMI_D2_P (HDMI_D2_P_1 ),
		.HDMI_D1_P (HDMI_D1_P_1 ),
		.HDMI_D0_P (HDMI_D0_P_1 )	
		
	);  
 
    
assign led_data = {3'b000,Sdr_rd_en};

    
clk_gen_rst_gen#(
    .DEVICE         (DEVICE     )
) u_clk_gen(
    .reset          (~key1      ),
    .clk_in         (clk_50     ),
    .rst_out        (reset_reg  ),
    .clk_125_out0   (temac_clk  ),
    .clk_125_out1   (clk_125_out),
    .clk_125_out2   (temac_clk90),
    .clk_12_5_out   (clk_12_5_out),
    .clk_1_25_out   (clk_1_25_out),
    .clk_25_out     (clk_25_out )
);

wire [15:0] rgb565_data;
wire rgb565_valid;
wire [31:0] processed_data;
wire processed_data_valid;

rgb888_to_rgb565 u_rgb888_to_rgb565 (
    .clk         (sdr_clk),
    .rst_n       (rst_n),
    .video_read_data (Sdr_rd_dout),   
    .video_read_en   (Sdr_rd_en),     
    .rgb565_data     (rgb565_data),   
    .rgb565_valid    (rgb565_valid)   
);


img_data_process #(
    .CMOS_H_PIXEL (11'd640),  
    .CMOS_V_PIXEL (11'd480)   
) u_img_data_process (
    .clk            (sdr_clk),                
    .rst_n          (rst_n),                  
    .img_data       (rgb565_data),            
    .img_data_valid (rgb565_valid),           
//    .frame_sync     (frame_start_pulse),    
    
    .processed_data (processed_data),         
    .data_valid     (processed_data_valid)    
);



wire [23:0] image_data;

udp_loopback#(
    .DEVICE(DEVICE)
)
 u2_udp_loopback
 (
    .app_rx_clk                 (sdr_clk              ),
    .app_tx_clk                 (udp_clk                ),
    .reset                      (reset                  ),//reset
    .udp_wrusedw                (udp_wrusedw),   
    
    .app_rx_data                (rgb565_data        ),
    .app_rx_data_valid          (rgb565_valid ),
    .app_rx_data_length         (16'd1280    ),
             
    .full_flag                  (full_flag),
    .udp_tx_ready               (udp_tx_ready           ),
    .app_tx_ack                 (app_tx_ack             ),
    .app_tx_data                (app_tx_data            ),
    .app_tx_data_request        (app_tx_data_request    ),
    .app_tx_data_valid          (app_tx_data_valid      ),
    .udp_data_length            (udp_data_length        )   
 );

//------------------------------------------------------------  
//UDP
//------------------------------------------------------------       
udp_ip_protocol_stack #
(
    .DEVICE                     (DEVICE                 ),
    .LOCAL_UDP_PORT_NUM         (LOCAL_UDP_PORT_NUM     ),
    .LOCAL_IP_ADDRESS           (LOCAL_IP_ADDRESS       ),
    .LOCAL_MAC_ADDRESS          (LOCAL_MAC_ADDRESS      )
)   
u3_udp_ip_protocol_stack    
(   
    .udp_rx_clk                 (udp_clk                ),
    .udp_tx_clk                 (udp_clk                ),
    .reset                      (reset                  ), 
 
    //app2udp signal
    .udp2app_tx_ready           (udp_tx_ready           ), //悬空output
    .udp2app_tx_ack             (app_tx_ack             ), //悬空output
    .app_tx_request             (app_tx_data_request    ), 
    .app_tx_data_valid          (app_tx_data_valid      ), 
    .app_tx_data                (app_tx_data            ), 
    .app_tx_data_length         (udp_data_length        ), 
    
    .app_tx_dst_port            (DST_UDP_PORT_NUM       ), 
    .ip_tx_dst_address          (DST_IP_ADDRESS         ), 
    
    //local parameter
    .input_local_udp_port_num      (input_local_udp_port_num      ),
    .input_local_udp_port_num_valid(input_local_udp_port_num_valid),
    .input_local_ip_address     (32'hc0a8f001),//input_local_ip_address     ),
    .input_local_ip_address_valid(1'b1),//input_local_ip_address_valid),
    
    //udp2app signal
    .app_rx_data_valid          (app_rx_data_valid      ), 
    .app_rx_data                (app_rx_data            ), 
    .app_rx_data_length         (app_rx_data_length     ), 
    .app_rx_port_num            (app_rx_port_num        ), 
    
    //temac signal
    .temac_rx_ready             (temac_rx_ready         ),//output
    .temac_rx_valid             (!temac_rx_valid        ),//input
    .temac_rx_data              (temac_rx_data          ),//input
    .temac_rx_sof               (temac_rx_sof           ),//input
    .temac_rx_eof               (temac_rx_eof           ),//input
    .temac_tx_ready             (temac_tx_ready         ),//input
    .temac_tx_valid             (temac_tx_valid         ),//output
    .temac_tx_data              (temac_tx_data          ),//output
    .temac_tx_sof               (temac_tx_sof           ),//output
    .temac_tx_eof               (temac_tx_eof           ),//output
`ifdef DEBUG_UDP
    .udp_debug_out              (udp_debug_out          ),
`endif
    .ip_rx_error                (                       ), 
    .arp_request_no_reply_error (                       )
);

//wire phy1_rgmii_rx_clk_0;
//wire phy1_rgmii_rx_clk_90;

////sdram时钟
//rx_pll u_rx_pll(
//	.refclk		(phy1_rgmii_rx_clk),
//    .reset       (1'b0),
//    .clk0_out	(phy1_rgmii_rx_clk_0),
//	.clk1_out	(phy1_rgmii_rx_clk_90)
//);


//------------------------------------------------------------  
//TEMAC
//------------------------------------------------------------  
temac_block#(
    .DEVICE               (DEVICE                   )
) u4_trimac_block
(
    .reset                (reset                    ),
    .gtx_clk              (temac_clk                ),//input   125M
    .gtx_clk_90           (temac_clk90              ),//input   125M
    .rx_clk               (rx_clk_int               ),//output  125M 25M    2.5M
    .rx_clk_en            (rx_clk_en_int            ),//output  1    12.5M  1.25M
    .rx_data              (rx_data                  ),
    .rx_data_valid        (rx_valid                 ),
    .rx_correct_frame     (rx_correct_frame         ),
    .rx_error_frame       (rx_error_frame           ),
    .rx_status_vector     (                         ),
    .rx_status_vld        (                         ),
//  .tri_speed            (tri_speed                ),//output
    .tx_clk               (tx_clk_int               ),//output  125M
    .tx_clk_en            (tx_clk_en_int            ),//output  1    12.5M  1.25M 占空比不��
    .tx_data              (tx_data                  ),
    .tx_data_en           (tx_valid                 ),
    .tx_rdy               (tx_rdy                   ),//temac_tx_ready
    .tx_stop              (tx_stop                  ),//input
    .tx_collision         (tx_collision             ),
    .tx_retransmit        (tx_retransmit            ),
    .tx_ifg_val           (tx_ifg_val               ),//input
    .tx_status_vector     (                         ),
    .tx_status_vld        (                         ),
    .pause_req            (pause_req                ),//input
    .pause_val            (pause_val                ),//input
    .pause_source_addr    (pause_source_addr        ),//input
    .unicast_address      (unicast_address          ),//input
    .mac_cfg_vector       (mac_cfg_vector           ),//input
    .rgmii_txd            (phy1_rgmii_tx_data       ),
    .rgmii_tx_ctl         (phy1_rgmii_tx_ctl        ),
    .rgmii_txc            (phy1_rgmii_tx_clk        ),
    .rgmii_rxd            (phy1_rgmii_rx_data       ),
    .rgmii_rx_ctl         (phy1_rgmii_rx_ctl        ),
    .rgmii_rxc            (phy1_rgmii_rx_clk        ),
    .inband_link_status   (                         ),
    .inband_clock_speed   (                         ),
    .inband_duplex_status (                         )
);


udp_clk_gen#(
    .DEVICE               (DEVICE                   )
)  u5_temac_clk_gen(           
    .reset                (~key1                    ),
    .tri_speed            (TRI_speed                ),
    .clk_125_in           (clk_125_out              ),//125M  
    .clk_12_5_in          (clk_12_5_out             ),//12.5M 
    .clk_1_25_in          (clk_1_25_out             ),//1.25M 
    .udp_clk_out          (udp_clk                  )
);


tx_client_fifo#
(
    .DEVICE               (DEVICE                   )
)
u6_tx_fifo
(
    .rd_clk               (tx_clk_int               ),
    .rd_sreset            (reset                    ),
    .rd_enable            (tx_clk_en_int            ),
    .tx_data              (tx_data                  ),
    .tx_data_valid        (tx_valid                 ),
    .tx_ack               (tx_rdy                   ),
    .tx_collision         (tx_collision             ),
    .tx_retransmit        (tx_retransmit            ),
    .overflow             (                         ),
                            
    .wr_clk               (udp_clk                  ),
    .wr_sreset            (reset                    ),
    .wr_data              (temac_tx_data            ),
    .wr_sof_n             (temac_tx_sof             ),
    .wr_eof_n             (temac_tx_eof             ),
    .wr_src_rdy_n         (temac_tx_valid           ),
    .wr_dst_rdy_n         (temac_tx_ready           ),//temac_tx_ready
    .wr_fifo_status       (                         )
);

rx_client_fifo#
(
    .DEVICE               (DEVICE                   )
)
u7_rx_fifo                  
(                           
    .wr_clk               (rx_clk_int               ),
    .wr_enable            (rx_clk_en_int            ),
    .wr_sreset            (reset                    ),
    .rx_data              (rx_data                  ),
    .rx_data_valid        (rx_valid                 ),
    .rx_good_frame        (rx_correct_frame         ),
    .rx_bad_frame         (rx_error_frame           ),
    .overflow             (                         ),
    .rd_clk               (udp_clk                  ),
    .rd_sreset            (reset                    ),
    .rd_data_out          (temac_rx_data            ),//output reg [7:0] rd_data_out,
    .rd_sof_n             (temac_rx_sof             ),//output reg       rd_sof_n,
    .rd_eof_n             (temac_rx_eof             ),//output           rd_eof_n,
    .rd_src_rdy_n         (temac_rx_valid           ),//output reg       rd_src_rdy_n,
    .rd_dst_rdy_n         (temac_rx_ready           ),//input            rd_dst_rdy_n,
    .rx_fifo_status       (                         )
);


endmodule

