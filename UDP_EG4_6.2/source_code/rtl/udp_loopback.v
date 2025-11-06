//`timescale 1ns / 1ps
////********************************************************************** 
//// -------------------------------------------------------------------
//// >>>>>>>>>>>>>>>>>>>>>>>Copyright Notice<<<<<<<<<<<<<<<<<<<<<<<<<<<< 
//// ------------------------------------------------------------------- 
////             /\ --------------- 
////            /  \ ------------- 
////           / /\ \ -----------
////          / /  \ \ ---------
////         / /    \ \ ------- 
////        / /      \ \ ----- 
////       / /_ _ _   \ \ --- 
////      /_ _ _ _ _\  \_\ -
////*********************************************************************** 
//// Author: suluyang 
//// Email:luyang.su@anlogic.com 
//// Date:2020/10/26 
//// Description: 
//// 
//// web：www.anlogic.com 
////------------------------------------------------------------------- 
////*********************************************************************/
//module udp_loopback(

//input   wire		app_rx_clk		   ,
//input   wire		app_tx_clk		   ,
//input   wire		reset              ,
//input   wire [31:0]	app_rx_data        ,
//input   wire		app_rx_data_valid  ,
//input   wire [15:0] app_rx_data_length ,
			
//input   wire		udp_tx_ready       ,
//input   wire		app_tx_ack         ,
//output  reg  [7:0] app_tx_data        ,
//output	reg  		app_tx_data_request,
//output	reg  		app_tx_data_valid  ,
//output  reg  [15:0]	udp_data_length	 ,  //s
//output  full_flag,
//output [11:0 ] udp_wrusedw		
//);
//parameter  			 	DEVICE            = "EG4";//"PH1","EG4"
//reg         app_tx_data_read;
//wire [11:0] udp_packet_fifo_data_cnt;//synthesis keep
//reg  [15:0] fifo_read_data_cnt;
//reg  [15:0] udp_data_length_reg_ff1;
//reg  [15:0] udp_data_length_reg_ff2;
//wire [31:0]  app_tx_data_reg;


//wire  [15:0] fifo_read_data_cnt_wire;
//assign fifo_read_data_cnt_wire =fifo_read_data_cnt ;
////assign app_tx_data = (fifo_read_data_cnt_wire == 3 )? app_tx_data_reg [7:0] : ((fifo_read_data_cnt_wire == 2 )? app_tx_data_reg [15:8] : ((fifo_read_data_cnt_wire == 1 )? app_tx_data_reg [23:16] : 0));


////// 正确赋值（基于 byte_cnt 选择当前像素的 R/G/B 分量）
////assign app_tx_data = (byte_cnt == 2'd0) ? app_tx_data_reg[23:16] :  // R 分量（高8位）
////                     (byte_cnt == 2'd1) ? app_tx_data_reg[15:8]  :  // G 分量（中8位）
////                     (byte_cnt == 2'd2) ? app_tx_data_reg[7:0]   : 8'd0;  // B 分量（低8位）


//reg [1:0]   STATE;
//localparam  WAIT_UDP_DATA   = 2'd0;
//localparam  WAIT_ACK        = 2'd1;
//localparam  SEND_UDP_DATA   = 2'd2;
//localparam  DELAY           = 2'd3;

//// assign udp_packet_fifo_data_cnt = 1;

//wire empty_flag;//synthesis keep

//ram_fifo#
//(
//	.DEVICE       	(DEVICE       	),//"PH1","EG4","SF1","EF2","EF3","AL"
//	.DATA_WIDTH_W 	(32				),//写数据位宽
//	.ADDR_WIDTH_W 	(12 			),//写地址位宽
//	.DATA_WIDTH_R 	(32 			),//读数据位宽
//	.ADDR_WIDTH_R 	(12 			),//读地址位宽
//	.SHOW_AHEAD_EN	(1				)//普通/SHOWAHEAD模式
//)
//udp_packet_fifo
//(
//	.rst			(reset				), 
//	.di				(app_rx_data		), 
//	.clkw			(app_rx_clk			), 
//	.we				(app_rx_data_valid	),
//	.clkr			(app_tx_clk			), 
//	.re				(app_tx_data_read	), 
//	.do				(app_tx_data_reg	), 
//	.empty_flag		(empty_flag				    ), 
//	.full_flag		(full_flag					), 
//	.wrusedw		(udp_wrusedw				), 
//	.rdusedw		(udp_packet_fifo_data_cnt)//udp_packet_fifo_data_cnt)
//);


//// fifo_sdr_data_2 udp_packet_fifo(
////    .rst			   			(reset	)	,  //asynchronous port,active hight
////    .clkw		   			(app_rx_clk		),  //write clock
////    .clkr		   			(app_tx_clk		),  //read clock
////    .we			   			(app_rx_data_valid			),  //write enable,active hight
////    .di			   			(app_rx_data			),  //write data
////    .re			   			(app_tx_data_read			),  //ead enable,active hight
////    .	dout		    	(app_tx_data_reg		),  //read data
////    . 	valid		     	(app_tx_data_valid		),  //read data valid flag
////    .	full_flag	    	(full_flag	),  //fifo full flag
////    .	empty_flag	    	(empty_flag	),  //fifo empty flag
////    .	afull		    	(		),  //fifo almost full flag
////    .	aempty		    	(		),  //fifo almost empty flag
////    .	wrusedw	  	    	(	)	,  	//	stored data number in fifo
////    .	rdusedw 	    	( 	)//available data number for read
 
//// );


//always@(posedge app_tx_clk or posedge reset)
//begin
//	if(reset) begin
//		udp_data_length_reg_ff1 <= 16'd0;
//		udp_data_length_reg_ff2 <= 16'd0;
//	end	
//	else if(app_rx_data_valid)
//	begin 
//		udp_data_length_reg_ff1 <= app_rx_data_length;
//		udp_data_length_reg_ff2 <= udp_data_length_reg_ff1;
//	end
//end

//reg [19:0]tx_cnt ;//synthesis keep
//always@(posedge app_tx_clk or posedge reset)
//begin
//	if(reset) begin
//		tx_cnt <= 20'd0;
//	end	
//	else if(app_tx_data_valid)
//	begin 
//    tx_cnt<=tx_cnt+1;
//	end
//end





//reg [15:0]cnt;

//// 字节计数器：0~3（对应32位数据的4个字节）
//reg [1:0] byte_cnt; 
//// 内部逻辑（其他保持不变）
////wire [31:0]  app_tx_data_reg;  // FIFO读出的32位数据


//always@(posedge app_tx_clk or posedge reset)
//begin
//	if(reset) begin
//		app_tx_data_request <= 1'b0;
//		app_tx_data_read 	<= 1'b0;
//		app_tx_data_valid 	<= 1'b0;
//		fifo_read_data_cnt 	<= 16'd0;
//		udp_data_length 	<= 16'd0;
//		STATE 				<= WAIT_UDP_DATA;
//		byte_cnt			<= 2'd0;  // 初始化字节计数器
//	end
//	else begin
//	   case(STATE)
//			WAIT_UDP_DATA: // 等待UDP发送就绪
//				begin
//					if((udp_packet_fifo_data_cnt > 12'd0)  && (~app_rx_data_valid) && udp_tx_ready) begin
//						app_tx_data_request <= 1'b1;
//						STATE 				<= WAIT_ACK;
//					end
//					else begin
//						app_tx_data_request <= 1'b0;
//						STATE 				<= WAIT_UDP_DATA;
//					end
//				end
//			WAIT_ACK: // 等待UDP发送应答
//				begin
//				   if(app_tx_ack) begin
//						app_tx_data_request <= 1'b0;
//						app_tx_data_read 	<= 1'b1;
//						app_tx_data_valid 	<= 1'b0;
//						udp_data_length 	<= udp_data_length_reg_ff2;
//						STATE 				<= SEND_UDP_DATA;
//					end
//					else begin
//						app_tx_data_request <= 1'b1;
//						app_tx_data_read	<= 1'b0;
//						app_tx_data_valid 	<= 1'b0;
//						udp_data_length 	<= 16'd0;
//						STATE 				<= WAIT_ACK;
//					end
//				end
//            SEND_UDP_DATA: // 发送UDP数据（32位拆分为4个字节）
//            begin
//                if(fifo_read_data_cnt >= udp_data_length_reg_ff2) begin
//                    // 总字节数达到目标，结束发送
//                    fifo_read_data_cnt  <= 16'd0;
//                    byte_cnt            <= 2'd0;
//                    app_tx_data_valid   <= 1'b0;
//                    app_tx_data_read    <= 1'b0;
//                    STATE               <= DELAY;
//                end
//                else begin
//                    case(byte_cnt)
//                        2'd0: begin
//                            app_tx_data <= app_tx_data_reg[31:24]; // 第1个字节（高8位）
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b0;
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 2'd1;
//                        end
//                        2'd1: begin
//                            app_tx_data <= app_tx_data_reg[23:16]; // 第2个字节
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b0;
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 2'd2;
//                        end
//                        2'd2: begin
//                            app_tx_data <= app_tx_data_reg[15:8];  // 第3个字节
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b0;
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 2'd3;
//                        end
//                        2'd3: begin
//                            app_tx_data <= app_tx_data_reg[7:0];   // 第4个字节
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b1; // 读完当前32位，触发读下一个
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 2'd0;
//                        end
//                    endcase
//                end
//            end
//			DELAY: // 帧间隙延时
//				begin
//					if(cnt<16'h00000fff)begin
//                    	cnt<=cnt+1'b1;
//						STATE 	<= DELAY;
//                        end
//               else begin
//                    cnt <= 16'd0;  // 重要：复位计数器
//                    STATE <= WAIT_UDP_DATA;
//				end
//              end  
//		endcase
//	end
//end


////always@(posedge app_tx_clk or posedge reset)
////begin
////	if(reset) begin
////		app_tx_data_request <= 1'b0;
////		app_tx_data_read 	<= 1'b0;
////		app_tx_data_valid 	<= 1'b0;
////		fifo_read_data_cnt 	<= 16'd0;
////		udp_data_length 	<= 16'd0;
////        cnt <=16'b0;
////		STATE 				<= WAIT_UDP_DATA;
////	end
////	else begin
////	   case(STATE)
////			WAIT_UDP_DATA: // 0
////				begin
////                    cnt<=16'b0;
////					if((udp_packet_fifo_data_cnt > 12'd0)  && (~app_rx_data_valid) && udp_tx_ready) begin
////                  //if(!empty_flag && (~app_rx_data_valid) && udp_tx_ready) begin
////                   // if( (~app_rx_data_valid) && udp_tx_ready) begin
////						app_tx_data_request <= 1'b1;
////						STATE 				<= WAIT_ACK;
////					end
////					else begin
////						app_tx_data_request <= 1'b0;
     
////						STATE 				<= WAIT_UDP_DATA;
////					end
////				end
////			WAIT_ACK: // 1
////				begin
////				   if(app_tx_ack) begin
////						app_tx_data_request <= 1'b0;
////						app_tx_data_read 	<= 1'b1;
////						app_tx_data_valid 	<= 1'b0;
////						udp_data_length 	<= udp_data_length_reg_ff2;//
////						STATE 				<= SEND_UDP_DATA;
////					end
////					else begin
////						app_tx_data_request <= 1'b1;
////						app_tx_data_read	<= 1'b0;
////						app_tx_data_valid 	<= 1'b0;
////						udp_data_length 	<= 16'd0;
////						STATE 				<= WAIT_ACK;
////					end
////				end
////            SEND_UDP_DATA: // 2
////            begin
               
////                if(fifo_read_data_cnt >= udp_data_length_reg_ff2) begin
////                    // 总字节数达到目标，结束发送
////                    fifo_read_data_cnt  <= 16'd0;
////                    byte_cnt            <= 2'd0;
////                    app_tx_data_valid   <= 1'b0;
////                    app_tx_data_read    <= 1'b0;
////                    STATE               <= DELAY;
////                end
////                else begin
////                    case(byte_cnt)
////                        2'd0: begin
////                            // 输出当前像素的R分量（高8位）
////                            app_tx_data_valid  <= 1'b1;
////                            app_tx_data_read   <= 1'b0; // 暂不读下一个像素
////                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
////                            byte_cnt           <= 2'd1; // 下次输出G分量
////                        end
////                        2'd1: begin
////                            // 输出当前像素的G分量（中8位）
////                            app_tx_data_valid  <= 1'b1;
////                            app_tx_data_read   <= 1'b0;
////                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
////                            byte_cnt           <= 2'd2; // 下次输出B分量
////                        end
////                        2'd2: begin
////                            // 输出当前像素的B分量（低8位）
////                            app_tx_data_valid  <= 1'b1;
////                            app_tx_data_read   <= 1'b1; // 读完当前像素，触发读下一个像素
////                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
////                            byte_cnt           <= 2'd0; // 重置字节计数器，准备处理下一个像素
////                        end
////                    endcase
////                end
////            end

////    			DELAY:
////				begin
////					if(cnt<16'h00000fff)begin
////                    	cnt<=cnt+1'b1;
////						STATE 	<= DELAY;
////                        end
////					else
////						STATE 	<= WAIT_UDP_DATA;
////				end
////			default: STATE 		<= WAIT_UDP_DATA;
////		endcase
////	end
////end

//endmodule




//module udp_loopback(
//    input   wire        app_rx_clk          ,
//    input   wire        app_tx_clk          ,
//    input   wire        reset               ,
//    input   wire [15:0] app_rx_data         ,  // 改为16位输入
//    input   wire        app_rx_data_valid   ,
//    input   wire [15:0] app_rx_data_length  ,
            
//    input   wire        udp_tx_ready        ,
//    input   wire        app_tx_ack          ,
//    output  reg  [7:0]  app_tx_data         ,
//    output  reg         app_tx_data_request ,
//    output  reg         app_tx_data_valid   ,
//    output  reg  [15:0] udp_data_length     ,  //s
//    output              full_flag           ,
//    output  [11:0]      udp_wrusedw         
//);

//parameter                 DEVICE            = "EG4";//"PH1","EG4"
//reg         app_tx_data_read;
//wire [11:0] udp_packet_fifo_data_cnt;//synthesis keep
//reg  [15:0] fifo_read_data_cnt;
//reg  [15:0] udp_data_length_reg_ff1;
//reg  [15:0] udp_data_length_reg_ff2;
//wire [15:0] app_tx_data_reg;  // 改为16位

//wire  [15:0] fifo_read_data_cnt_wire;
//assign fifo_read_data_cnt_wire = fifo_read_data_cnt;

//reg [1:0]   STATE;
//localparam  WAIT_UDP_DATA   = 2'd0;
//localparam  WAIT_ACK        = 2'd1;
//localparam  SEND_UDP_DATA   = 2'd2;
//localparam  DELAY           = 2'd3;

//wire empty_flag;//synthesis keep

//// FIFO实例化，数据宽度改为16位
//ram_fifo#
//(
//    .DEVICE        (DEVICE        ),//"PH1","EG4","SF1","EF2","EF3","AL"
//    .DATA_WIDTH_W  (16            ),//写数据位宽改为16
//    .ADDR_WIDTH_W  (12            ),//写地址位宽
//    .DATA_WIDTH_R  (16            ),//读数据位宽改为16
//    .ADDR_WIDTH_R  (12            ),//读地址位宽
//    .SHOW_AHEAD_EN (1             )//普通/SHOWAHEAD模式
//)
//udp_packet_fifo
//(
//    .rst        (reset              ), 
//    .di         (app_rx_data        ), 
//    .clkw       (app_rx_clk         ), 
//    .we         (app_rx_data_valid  ),
//    .clkr       (app_tx_clk         ), 
//    .re         (app_tx_data_read   ), 
//    .do         (app_tx_data_reg    ), 
//    .empty_flag (empty_flag         ), 
//    .full_flag  (full_flag          ), 
//    .wrusedw    (udp_wrusedw        ), 
//    .rdusedw    (udp_packet_fifo_data_cnt)
//);

//// UDP数据长度寄存器
//always@(posedge app_tx_clk or posedge reset)
//begin
//    if(reset) begin
//        udp_data_length_reg_ff1 <= 16'd0;
//        udp_data_length_reg_ff2 <= 16'd0;
//    end    
//    else begin
//        udp_data_length_reg_ff1 <= app_rx_data_length;
//        udp_data_length_reg_ff2 <= udp_data_length_reg_ff1;
//    end
//end

//reg [19:0] tx_cnt;//synthesis keep
//always@(posedge app_tx_clk or posedge reset)
//begin
//    if(reset) begin
//        tx_cnt <= 20'd0;
//    end    
//    else if(app_tx_data_valid) begin
//        tx_cnt <= tx_cnt + 1;
//    end
//end

//reg [15:0] cnt;

//// 字节计数器：0~1（对应16位数据的2个字节）
//reg byte_cnt; 

//// 主状态机
//always@(posedge app_tx_clk or posedge reset)
//begin
//    if(reset) begin
//        app_tx_data_request <= 1'b0;
//        app_tx_data_read    <= 1'b0;
//        app_tx_data_valid   <= 1'b0;
//        fifo_read_data_cnt  <= 16'd0;
//        udp_data_length     <= 16'd0;
//        STATE               <= WAIT_UDP_DATA;
//        byte_cnt            <= 1'b0;  // 初始化字节计数器
//    end
//    else begin
//        case(STATE)
//            WAIT_UDP_DATA: // 等待UDP发送就绪
//                begin
//                    if((udp_packet_fifo_data_cnt > 12'd0) && (~app_rx_data_valid) && udp_tx_ready) begin
//                        app_tx_data_request <= 1'b1;
//                        STATE               <= WAIT_ACK;
//                    end
//                    else begin
//                        app_tx_data_request <= 1'b0;
//                        STATE               <= WAIT_UDP_DATA;
//                    end
//                end
//            WAIT_ACK: // 等待UDP发送应答
//                begin
//                   if(app_tx_ack) begin
//                        app_tx_data_request <= 1'b0;
//                        app_tx_data_read    <= 1'b1;
//                        app_tx_data_valid   <= 1'b0;
//                        udp_data_length     <= udp_data_length_reg_ff2;
//                        STATE               <= SEND_UDP_DATA;
//                    end
//                    else begin
//                        app_tx_data_request <= 1'b1;
//                        app_tx_data_read    <= 1'b0;
//                        app_tx_data_valid   <= 1'b0;
//                        udp_data_length     <= 16'd0;
//                        STATE               <= WAIT_ACK;
//                    end
//                end
//            SEND_UDP_DATA: // 发送UDP数据（16位拆分为2个字节）
//            begin
//                if(fifo_read_data_cnt >= udp_data_length_reg_ff2) begin
//                    // 总字节数达到目标，结束发送
//                    fifo_read_data_cnt  <= 16'd0;
//                    byte_cnt            <= 1'b0;
//                    app_tx_data_valid   <= 1'b0;
//                    app_tx_data_read    <= 1'b0;
//                    STATE               <= DELAY;
//                end
//                else begin
//                    case(byte_cnt)
//                        1'b0: begin
//                            app_tx_data <= app_tx_data_reg[15:8]; // 高8位
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b0;
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 1'b1;
//                        end
//                        1'b1: begin
//                            app_tx_data <= app_tx_data_reg[7:0];  // 低8位
//                            app_tx_data_valid  <= 1'b1;
//                            app_tx_data_read   <= 1'b1; // 读完当前16位，触发读下一个
//                            fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
//                            byte_cnt           <= 1'b0;
//                        end
//                    endcase
//                end
//            end
//            DELAY: // 帧间隙延时
//                begin
//                    if(cnt < 16'h00000fff) begin
//                        cnt <= cnt + 1'b1;
//                        STATE <= DELAY;
//                    end
//                    else begin
//                        cnt <= 16'd0;  // 重要：复位计数器
//                        STATE <= WAIT_UDP_DATA;
//                    end
//                end  
//        endcase
//    end
//end

//endmodule


 module udp_loopback(
    input   wire        app_rx_clk          ,
    input   wire        app_tx_clk          ,
    input   wire        reset               ,
    input   wire [15:0] app_rx_data         ,
    input   wire        app_rx_data_valid   ,
    input   wire [15:0] app_rx_data_length  ,
            
    input   wire        udp_tx_ready        ,
    input   wire        app_tx_ack          ,
    output  reg  [7:0]  app_tx_data         ,
    output  reg         app_tx_data_request ,
    output  reg         app_tx_data_valid   ,
    output  reg  [15:0] udp_data_length     ,
    output              full_flag           ,
    output  [11:0]      udp_wrusedw         
);

parameter                 DEVICE            = "EG4";
reg         app_tx_data_read;
wire [11:0] udp_packet_fifo_data_cnt;
reg  [15:0] fifo_read_data_cnt;
reg  [15:0] udp_data_length_reg_ff1;
reg  [15:0] udp_data_length_reg_ff2;
wire [15:0] app_tx_data_reg;

reg [1:0]   STATE;
localparam  WAIT_UDP_DATA   = 2'd0;
localparam  WAIT_ACK        = 2'd1;
localparam  SEND_UDP_DATA   = 2'd2;
localparam  DELAY           = 2'd3;

wire empty_flag;

// FIFO实例化
ram_fifo#
(
    .DEVICE        (DEVICE        ),
    .DATA_WIDTH_W  (16            ),
    .ADDR_WIDTH_W  (12            ),
    .DATA_WIDTH_R  (16            ),
    .ADDR_WIDTH_R  (12            ),
    .SHOW_AHEAD_EN (1             )
)
udp_packet_fifo
(
    .rst        (reset              ), 
    .di         (app_rx_data        ), 
    .clkw       (app_rx_clk         ), 
    .we         (app_rx_data_valid  ),
    .clkr       (app_tx_clk         ), 
    .re         (app_tx_data_read   ), 
    .do         (app_tx_data_reg    ), 
    .empty_flag (empty_flag         ), 
    .full_flag  (full_flag          ), 
    .wrusedw    (udp_wrusedw        ), 
    .rdusedw    (udp_packet_fifo_data_cnt)
);

// UDP数据长度寄存器 - 修正时序
always@(posedge app_tx_clk or posedge reset)
begin
    if(reset) begin
        udp_data_length_reg_ff1 <= 16'd0;
        udp_data_length_reg_ff2 <= 16'd0;
    end    
    else if(app_rx_data_valid) begin  // 只在数据有效时更新
        udp_data_length_reg_ff1 <= app_rx_data_length;
        udp_data_length_reg_ff2 <= udp_data_length_reg_ff1;
    end
end

reg [19:0] tx_cnt;
always@(posedge app_tx_clk or posedge reset)
begin
    if(reset) begin
        tx_cnt <= 20'd0;
    end    
    else if(app_tx_data_valid) begin
        tx_cnt <= tx_cnt + 1;
    end
end

reg [15:0] cnt;

// 字节计数器：0~1（对应16位数据的2个字节）
reg byte_cnt; 

// 主状态机 - 修正版本
always@(posedge app_tx_clk or posedge reset)
begin
    if(reset) begin
        app_tx_data_request <= 1'b0;
        app_tx_data_read    <= 1'b0;
        app_tx_data_valid   <= 1'b0;
        fifo_read_data_cnt  <= 16'd0;
        udp_data_length     <= 16'd0;
        STATE               <= WAIT_UDP_DATA;
        byte_cnt            <= 1'b0;
        cnt                 <= 16'd0;
    end
    else begin
        case(STATE)
            WAIT_UDP_DATA: // 等待UDP发送就绪
                begin
                    app_tx_data_valid <= 1'b0;
                    app_tx_data_read  <= 1'b0;
                    if((udp_packet_fifo_data_cnt > 12'd0) && udp_tx_ready) begin
                        app_tx_data_request <= 1'b1;
                        STATE               <= WAIT_ACK;
                    end
                    else begin
                        app_tx_data_request <= 1'b0;
                        STATE               <= WAIT_UDP_DATA;
                    end
                end
            WAIT_ACK: // 等待UDP发送应答
                begin
                   if(app_tx_ack) begin
                        app_tx_data_request <= 1'b0;
                        app_tx_data_valid   <= 1'b0;
                        udp_data_length     <= udp_data_length_reg_ff2;
                        fifo_read_data_cnt  <= 16'd0;
                        byte_cnt            <= 1'b0;
                        STATE               <= SEND_UDP_DATA;
                    end
                    else begin
                        app_tx_data_request <= 1'b1;
                        STATE               <= WAIT_ACK;
                    end
                end
            SEND_UDP_DATA: // 发送UDP数据（16位拆分为2个字节）
            begin
                app_tx_data_request <= 1'b0;
                
                // 检查是否达到指定字节数
                if(fifo_read_data_cnt >= udp_data_length_reg_ff2) begin
                    app_tx_data_valid <= 1'b0;
                    app_tx_data_read  <= 1'b0;
                    STATE             <= DELAY;
                end
                else begin
                    app_tx_data_valid <= 1'b1;
                    
                    case(byte_cnt)
                        1'b0: begin
                            // 发送高8位
                            app_tx_data <= app_tx_data_reg[15:8];
                            app_tx_data_read <= 1'b0;  // 不读取新数据
                            byte_cnt <= 1'b1;
                        end
                        1'b1: begin
                            // 发送低8位，并读取下一个16位数据
                            app_tx_data <= app_tx_data_reg[7:0];
                            app_tx_data_read <= 1'b1;  // 读取下一个数据
                            byte_cnt <= 1'b0;
                        end
                    endcase
                    
                    fifo_read_data_cnt <= fifo_read_data_cnt + 1'b1;
                end
            end
            DELAY: // 帧间隙延时
                begin
                    app_tx_data_valid <= 1'b0;
                    app_tx_data_read  <= 1'b0;
                    if(cnt < 16'h00000fff) begin
                        cnt <= cnt + 1'b1;
                        STATE <= DELAY;
                    end
                    else begin
                        cnt <= 16'd0;
                        STATE <= WAIT_UDP_DATA;
                    end
                end  
            default: STATE <= WAIT_UDP_DATA;
        endcase
    end
end

endmodule



