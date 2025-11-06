module image_pro
(
	input	wire			i_clk			, //时钟输入
	input	wire			i_rst_n			, //复位
	input	wire	[2:0]	key_choose		,
	
	input	wire	[23:0]	i_data			, //输入RGB图像 
	output	wire	[23:0]	o_data			  //输出8bits的灰度图像
);

reg		[23:0]	data_r;             //摄像头数据
wire	[23:0]	gray_data;          //图像灰度化
wire	[23:0]	brightness_data;    //亮度增强
wire	[23:0]	contrast_data;      //对比度增强
wire    [23:0]  sobel_data;
wire    [23:0]  binary_data;


//先对输入的视频时序打一拍，改善时序
always @(posedge i_clk) begin 
	data_r<=i_data ;
end 


//图像灰度化
image_gray image_gray_inst
(
	. i_clk		(i_clk		)		, //时钟输入
	. i_rst_n	(i_rst_n	)		, //复位
	. i_data	(data_r		)		, //输入RGB图像
	. o_data	(gray_data	)		  //输出8bits的灰度图像
);

//亮度增强
image_brightness image_brightness_inst(
    .i_clk   (i_clk),
    .i_rst_n (i_rst_n),
    .i_data  (data_r),
    .o_data  (brightness_data)
);

//对比度增强
image_contrast image_contrast_inst(
    .i_clk   (i_clk),
    .i_rst_n (i_rst_n),
    .i_data  (data_r),
    .o_data  (contrast_data)
);

// Sobel边缘检测（输入灰度图，输出边缘图）
image_sobel image_sobel_inst(
    .i_clk      (i_clk),
    .i_rst_n    (i_rst_n),
    .i_data     (gray_data),     // 建议输入灰度图像
    .o_data     (sobel_data)
);

//// 图像二值化（阈值处理，输入可为Sobel结果）
//image_bin image_bin_inst(
//    .i_clk      (i_clk),
//    .i_rst_n    (i_rst_n),
//    .i_data     (sobel_data),
//    .o_data     (binary_data)
//);

//数据选择
data_choose data_choose_inst(
    .i_clk       (i_clk),
    .i_rst_n     (i_rst_n),
    .key_choose  (key_choose),

    .in0_data    (data_r),          //原图
    .in1_data    (gray_data),       //灰度图
    .in2_data    (brightness_data), //亮度增强
    .in3_data    (contrast_data),   //对比度增强
    .in4_data   (sobel_data),      // Sobel边缘检测

    .out_data    (o_data)
);

endmodule 