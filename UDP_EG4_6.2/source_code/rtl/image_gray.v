//图像灰度化
//Author:麝月小兴兴
//Time:2023-11-16

//计算公式：Y=0.299 * R + 0.587 * G + 0.114 * B
//硬件实现：Y*256=77*R+150*G+29*B

//乘法和加法各延时一个时钟周期，共计延时两个时钟周期

module image_gray
(
	input	wire			i_clk			, //时钟输入
	input	wire			i_rst_n			, //复位

	input	wire	[23:0]	i_data			, //输入RGB图像
	output	wire	[23:0]	o_data			  //输出8bits的灰度图像
);

//wire or reg define
wire [7:0] r_data = i_data[23:16];
wire [7:0] g_data = i_data[15:8];
wire [7:0] b_data = i_data[7:0];

reg		[15:0]		r_mul		;
reg		[15:0]		g_mul		;
reg		[15:0]		b_mul		;
reg		[15:0]		data_add	;
wire	[7:0]		gray_data	;

//main code

//乘法：一个时钟周期
always @(posedge i_clk or negedge i_rst_n) begin
	if(!i_rst_n) begin 
		r_mul<=16'd0;
		g_mul<=16'd0;
		b_mul<=16'd0;
	end 
	else begin
		r_mul<=r_data*8'd77;
		g_mul<=g_data*8'd150;
		b_mul<=b_data*8'd29;
	end 
end 

//加法：一个时钟周期
assign gray_data=data_add[15:8];
always @ (posedge i_clk or negedge i_rst_n) begin 
	if(!i_rst_n)
		data_add<=16'd0;
	else 
		data_add<=r_mul+g_mul+b_mul ;
end 


//输出视频
assign o_data = {3{gray_data}} ;

endmodule
