`timescale 1ns/1ps
module frame_fifo_read                                                                                                   
#
(
	parameter MEM_DATA_BITS          = 32,
	parameter ADDR_BITS              = 21,
	parameter BURST_BITS             = 9,
	parameter FIFO_DEPTH             = 512,
	parameter BURST_SIZE             = 128
)               
(
	input                            rst,                  
	input                            mem_clk,                    // external memory controller user interface clock
	input							 Sdr_init_done,
	input							 Sdr_init_ref_vld,
    input							 Sdr_busy,
    input							 Sdr_rd_en,
	input							 App_wr_busy,
    output							 O_rd_busy,
	/*
    output reg                       rd_burst_req,               // to external memory controller,send out a burst read request  
	output reg[BURST_BITS - 1:0]     rd_burst_len,               // to external memory controller,data length of the burst read request, not bytes 
	output reg[ADDR_BITS - 1:0]      rd_burst_addr,              // to external memory controller,base address of the burst read request
	input                            rd_burst_data_valid,        // from external memory controller,read request data valid    
	input                            rd_burst_finish,            // from external memory controller,burst read finish
	*/
	output 							 App_rd_en,
	output  [ADDR_BITS - 1:0]		 App_rd_addr,
	
    
    
    // 1. 新增 UDP 缓存状态输入（关键：替代 read_req 的触发依据）
    input [11:0]                    udp_wrusedw,  // UDP 发送 FIFO 已用深度
    output                      reg    frame_start_pulse,
    
//	input                            read_req,                   // data read module read request,keep '1' until read_req_ack = '1'
//	output reg                       read_req_ack,               // data read module read request response
	output                           read_finish,                // data read module read request finish
	input[ADDR_BITS - 1:0]           read_addr_0,                // data read module read request base address 0, used when read_addr_index = 0
	input[ADDR_BITS - 1:0]           read_addr_1,                // data read module read request base address 1, used when read_addr_index = 1
	input[ADDR_BITS - 1:0]           read_addr_2,                // data read module read request base address 1, used when read_addr_index = 2
	input[ADDR_BITS - 1:0]           read_addr_3,                // data read module read request base address 1, used when read_addr_index = 3
	input[1:0]                       read_addr_index,            // select valid base address from read_addr_0 read_addr_1 read_addr_2 read_addr_3
	input[ADDR_BITS - 1:0]           read_len,                   // data read module read request data length
	output reg                       fifo_aclr,                  // to fifo asynchronous clear
	input[9:0]                      wrusedw                     // from fifo write used words

);
localparam ONE                       = 256'd1;                   //256 bit '1'   you can use ONE[n-1:0] for n bit '1'
localparam ZERO                      = 256'd0;                   //256 bit '0'
//read state machine code
localparam S_IDLE                    = 0;                        //idle state,waiting for frame read
localparam S_ACK                     = 1;                        //read request response
localparam S_CHECK_FIFO              = 2;                        //check the FIFO status, ensure that there is enough space to burst read
localparam S_READ_BURST              = 3;                        //begin a burst read
localparam S_READ_BURST_END          = 4;                        //a burst read complete
localparam S_END                     = 5;                        //a frame of data is read to complete

//reg                                  read_req_d0;                //asynchronous read request, synchronize to 'mem_clk' clock domain,first beat
//reg                                  read_req_d1;                //second
//reg                                  read_req_d2;                //third,Why do you need 3 ? Here's the design habit
//reg[ADDR_BITS - 1:0]                 read_len_d0;                //asynchronous read_len(read data length), synchronize to 'mem_clk' clock domain first
//reg[ADDR_BITS - 1:0]                 read_len_d1;                //second
reg[ADDR_BITS - 1:0]                 read_len_latch;             //lock read data length
reg[ADDR_BITS - 1:0]                 read_cnt;                   //read data counter
reg[3:0]                             state;                      //state machine
//reg[1:0]                             read_addr_index_d0;         //synchronize to 'mem_clk' clock domain first
//reg[1:0]                             read_addr_index_d1;         //synchronize to 'mem_clk' clock domain second
reg [ADDR_BITS - 1:0]	 App_rd_addr_r;

reg [BURST_BITS - 1:0]				burst_cnt;
wire								rd_burst_finish;
reg App_rd_en_r;
reg App_rd_en_d0;


wire rd_vld;
reg [3:0] rd_delay;

assign App_rd_addr = {App_rd_addr_r[ADDR_BITS - 1:0]};
assign rd_vld = (state == S_READ_BURST && burst_cnt >= BURST_SIZE);

assign O_rd_busy = (state == S_READ_BURST);//读指令期间
//burst_cnt代表发送的读指令
//但rd_burst_finish需要在发送完十个时钟后拉高，此时数据全部读出
assign rd_burst_finish = (rd_vld && rd_delay == 4'd10);
assign read_finish = (state == S_END) ? 1'b1 : 1'b0;             //read finish at state 'S_END'
assign App_rd_en = App_rd_en_d0;
//always@(posedge mem_clk or posedge rst)
//begin
//	if(rst == 1'b1)
//	begin
//		read_req_d0    <=  1'b0;
//		read_req_d1    <=  1'b0;
//		read_req_d2    <=  1'b0;
//		read_len_d0    <=  ZERO[ADDR_BITS - 1:0];               //equivalent to read_len_d0 <= 0;
//		read_len_d1    <=  ZERO[ADDR_BITS - 1:0];               //equivalent to read_len_d1 <= 0;
//		read_addr_index_d0 <= 2'b00;
//		read_addr_index_d1 <= 2'b00;
//	end
//	else
//	begin
//		read_req_d0    <=  read_req;
//		read_req_d1    <=  read_req_d0;
//		read_req_d2    <=  read_req_d1;     
//		read_len_d0    <=  read_len;
//		read_len_d1    <=  read_len_d0; 
//		read_addr_index_d0 <= read_addr_index;
//		read_addr_index_d1 <= read_addr_index_d0;
		
//	end 
//end




// 突发读完成延迟计数器（匹配SDRAM读数据输出时序）
always @(posedge mem_clk or posedge rst)
begin
	if(rst || App_rd_en)begin
        rd_delay <= 4'd0;
    end
    else if(rd_delay < 4'd10)begin
    	rd_delay <= rd_delay + 1'b1;
    end
end



// 读地址、突发计数器、读使能输出逻辑
always @(posedge mem_clk or posedge rst)
begin
	if(rst == 1'b1)
	begin
		burst_cnt <= ZERO[BURST_BITS - 1:0];
		App_rd_addr_r <= ZERO[ADDR_BITS - 1:0];
		App_rd_en_d0 <= 1'b0;
	end
	else begin
		// 突发计数器：仅突发读态递增，其他态重置或保持	
		if(state == S_CHECK_FIFO)
			burst_cnt <= ZERO[BURST_BITS - 1:0];
		else if(App_rd_en)
			burst_cnt <= burst_cnt + 1'b1;
		else
			burst_cnt <= burst_cnt;
		// 读地址：S_ACK态锁存起始地址，突发读态递增，其他态保持
		if(state == S_ACK)
			begin
                // 按输入的地址索引（read_addr_index）选择起始地址
                case(read_addr_index)
                    2'd0: App_rd_addr_r <= read_addr_0;  // 索引0：选择read_addr_0
                    2'd1: App_rd_addr_r <= read_addr_1;  // 索引1：选择read_addr_1
                    2'd2: App_rd_addr_r <= read_addr_2;  // 索引2：选择read_addr_2
                    2'd3: App_rd_addr_r <= read_addr_3;  // 索引3：选择read_addr_3
                    default: App_rd_addr_r <= read_addr_0;  // 默认选择0
                endcase			
            end
		else if(App_rd_en)
			App_rd_addr_r <= App_rd_addr_r + 1'b1;
		else
			App_rd_addr_r <= App_rd_addr_r;
		//
		if(App_rd_en_r && burst_cnt + App_rd_en < BURST_SIZE)
			App_rd_en_d0 <= 1'b1;
		else
			App_rd_en_d0 <= 1'b0;
	
	end		
end

//// 移除原有的 reg frame_start_pulse_r 和 assign 语句
//reg frame_start_pulse;  // 直接作为输出寄存器

//// 控制 frame_start_pulse 的时序逻辑
//always @(posedge mem_clk or posedge rst) begin
//    if(rst == 1'b1) begin
//        frame_start_pulse <= 1'b0;
//    end else begin
//        frame_start_pulse <= (state == S_ACK && read_cnt == 16'd0) ? 1'b1 : 1'b0;
//    end
//end

// 控制 frame_start_pulse 的时序逻辑，延长脉冲宽度以提高可捕获性
reg frame_start_pulse_d1, frame_start_pulse_d2;
always @(posedge mem_clk or posedge rst) begin
    if(rst == 1'b1) begin
        frame_start_pulse <= 1'b0;
        frame_start_pulse_d1 <= 1'b0;
        frame_start_pulse_d2 <= 1'b0;
    end else begin
        // 原始触发条件：S_ACK状态且read_cnt为0时产生脉冲
        frame_start_pulse <= (state == S_ACK && read_cnt == 16'd0);
        // 打拍延长脉冲宽度（保持3个时钟周期高电平）
        frame_start_pulse_d1 <= frame_start_pulse;
        frame_start_pulse_d2 <= frame_start_pulse_d1;
        // 最终输出仍为frame_start_pulse，通过或逻辑合并延长后的脉冲
        frame_start_pulse <= frame_start_pulse || frame_start_pulse_d1 || frame_start_pulse_d2;
    end
end



// 核心状态机逻辑（重构：基于UDP需求触发，删除read_req依赖）

always@(posedge mem_clk or posedge rst)
begin
	if(rst == 1'b1)
	begin
		state <= S_IDLE;
		read_len_latch <= ZERO[ADDR_BITS - 1:0];
		
		//rd_burst_addr <= ZERO[ADDR_BITS - 1:0];
		//rd_burst_req <= 1'b0;
		App_rd_en_r <= 1'b0;
		
		read_cnt <= ZERO[ADDR_BITS - 1:0];
		fifo_aclr <= 1'b0;
		//rd_burst_len <= ZERO[BURST_BITS - 1:0];
//		read_req_ack <= 1'b0;
	end
	else
		case(state)
			//idle state,waiting for read, read_req_d2 == '1' goto the 'S_ACK'
			S_IDLE:
			begin
//				if(read_req_d2 == 1'b1 && Sdr_init_done)
   				if((udp_wrusedw < 12'd2048) && Sdr_init_done && (read_cnt < read_len))           
				begin
					state <= S_ACK;
				end
//				read_req_ack <= 1'b0;
			end
			//'S_ACK' state completes the read request response, the FIFO reset, the address latch, and the data length latch
			S_ACK:
			begin
				state <= S_CHECK_FIFO;        // 直接跳转，无需等待外部请求
				fifo_aclr <= 1'b0;            // FIFO复位完成（提前复位，确保空间干净）
				read_len_latch <= read_len;   // 锁存单帧总长度（避免外部修改）
				read_cnt <= ZERO[ADDR_BITS - 1:0];  // 重置读计数器（新帧开始）
			end
            
			// FIFO空间检查态：FIFO有足够空间+SDRAM不忙时，进入突发读态
			S_CHECK_FIFO:
			begin
				// 触发条件：FIFO剩余空间≥突发长度 + SDRAM不写 + SDRAM不忙
				if(wrusedw < (FIFO_DEPTH - BURST_SIZE) && ~App_wr_busy && ~Sdr_busy)
				begin
					state <= S_READ_BURST;
					App_rd_en_r <= 1'b1;  // 使能SDRAM读：开始单轮突发读
				end
				//if the FIFO space is a burst read request, goto burst read state
			end

			
			S_READ_BURST:
			begin
				//burst finish  
				if(rd_burst_finish == 1'b1)
				begin
					App_rd_en_r <= 1'b0;
					state <= S_READ_BURST_END;
					//read counter + burst length
					read_cnt <= read_cnt + BURST_SIZE[ADDR_BITS - 1:0];
					//the next burst read address is generated
					//rd_burst_addr <= rd_burst_addr + BURST_SIZE[ADDR_BITS - 1:0];
				end     
			end
			S_READ_BURST_END:
		    begin
				if(read_cnt < read_len_latch)  // 未读完当前帧：继续下一轮突发
				begin
					state <= S_CHECK_FIFO;
				end
				else  // 读完当前帧：进入完成态，准备下一轮循环
				begin
					state <= S_END;
				end
			end

			// 一帧完成态：重置状态到空闲态，准备下一轮读（循环读最新帧）
			S_END:
			begin
				state <= S_IDLE;
                read_cnt <= ZERO[ADDR_BITS - 1:0];  // 新增：读完一帧后重置计数器
			end
			default:
				state <= S_IDLE;
		endcase
end
endmodule
