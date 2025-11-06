module rgb888_to_rgb565 (
    input                   clk         ,  // 时钟（与 video_read_data 同频，建议用 video_clk）
    input                   rst_n       ,  // 复位（低电平有效）
    input         [31:0]    video_read_data,  // 输入 32 位数据（来自 SDRAM 读取）
    input                   video_read_en,   // 输入数据有效信号（与 video_read_data 同步）

    
    
    output reg    [15:0]    rgb565_data ,  // 输出 16 位 RGB565 数据（R5G6B5）
    output reg              rgb565_valid   // 输出数据有效信号（与 rgb565_data 同步）
);

// 步骤 1：从 32 位数据中提取 24 位 RGB888 有效数据
// 参考原代码 video_delay 模块的 read_data = video_read_data[31:8]，高 24 位为 RGB888
wire [23:0] rgb888_data;
assign rgb888_data = video_read_data[23:0];  // [31:24] R8, [23:16] G8, [15:8] B8

// 步骤 2：RGB888 转 RGB565（R5G6B5）
// R8 取高 5 位（bit7~3），G8 取高 6 位（bit7~2），B8 取高 5 位（bit7~3）
reg [15:0] rgb565_temp;
always @(*) begin
    rgb565_temp[15:11] = rgb888_data[23:19];  // R5 = R8[7:3]
    rgb565_temp[10:5]  = rgb888_data[15:10];  // G6 = G8[7:2]
    rgb565_temp[4:0]   = rgb888_data[7:3];    // B5 = B8[7:3]
end

// 步骤 3：同步输出（与输入有效信号保持时序一致）
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        rgb565_data  <= 16'd0;
        rgb565_valid <= 1'b0;
    end else begin
        rgb565_data  <= rgb565_temp;          // 输出转换后的 RGB565 数据
        rgb565_valid <= video_read_en;        // 输出有效信号与输入有效信号同步
    end
end

endmodule
