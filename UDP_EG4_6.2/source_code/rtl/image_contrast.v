//图像对比度增强
//Author:麝月小兴兴
//Time:2023-11-24

module image_contrast
(
	input	wire			i_clk			, //时钟输入
	input	wire			i_rst_n			, //复位

	input	wire	[23:0]	i_data			, //输入RGB图像
	output	wire	[23:0]	o_data			  //输出RGB增强后的图像
);

//增强倍数，可根据需要调整
parameter CONTRAST_MUL = 2; //乘以2，相当于增强对比度

//增强后寄存器
reg [7:0] r_enh;
reg [7:0] g_enh;
reg [7:0] b_enh;

//视频时序寄存器
reg [23:0] data_r;

//对比度增强逻辑
always @(posedge i_clk or negedge i_rst_n) begin
	if(!i_rst_n) begin
		r_enh <= 8'd0;
		g_enh <= 8'd0;
		b_enh <= 8'd0;
	end
	else begin
		r_enh <= (i_data[23:16] * CONTRAST_MUL > 8'd255) ? 8'd255 : i_data[23:16] * CONTRAST_MUL;
		g_enh <= (i_data[15:8]  * CONTRAST_MUL > 8'd255) ? 8'd255 : i_data[15:8]  * CONTRAST_MUL;
		b_enh <= (i_data[7:0]   * CONTRAST_MUL > 8'd255) ? 8'd255 : i_data[7:0]   * CONTRAST_MUL;
	end
end

//视频时序延时（保持时序同步）
always @(posedge i_clk or negedge i_rst_n) begin
	if(!i_rst_n)
		data_r <= 24'd0;
	else
		data_r <= i_data;
end

//输出增强后的RGB图像
assign o_data = {r_enh, g_enh, b_enh};

endmodule