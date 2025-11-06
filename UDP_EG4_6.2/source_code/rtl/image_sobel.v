module image_sobel (
    input               i_clk,
    input               i_rst_n,
    input       [23:0]  i_data,     // 输入灰度图像（R=G=B）
    output  reg [23:0]  o_data      // 输出边缘图
);

    // 提取灰度分量
    wire [7:0] gray = i_data[7:0];

    // 3×3 窗口缓存（行缓存 + 移位寄存器）
    reg [7:0] line0 [0:2];
    reg [7:0] line1 [0:2];
    reg [7:0] line2 [0:2];

    // 窗口滑动
    always @(posedge i_clk or negedge i_rst_n) begin
        if(!i_rst_n) begin
            line0[0]<=0; line0[1]<=0; line0[2]<=0;
            line1[0]<=0; line1[1]<=0; line1[2]<=0;
            line2[0]<=0; line2[1]<=0; line2[2]<=0;
        end else begin
            // 模拟窗口滑动（此处省略行缓存逻辑，可替换为完整滑窗模块）
            line0[0] <= line0[1];
            line0[1] <= line0[2];
            line0[2] <= line1[0];

            line1[0] <= line1[1];
            line1[1] <= line1[2];
            line1[2] <= line2[0];

            line2[0] <= line2[1];
            line2[1] <= line2[2];
            line2[2] <= gray;
        end
    end

    // Sobel卷积核计算
    wire signed [10:0] gx = 
        -line0[0] - (line1[0]<<1) - line2[0]
        + line0[2] + (line1[2]<<1) + line2[2];

    wire signed [10:0] gy =
        -line0[0] - (line0[1]<<1) - line0[2]
        + line2[0] + (line2[1]<<1) + line2[2];

    wire [10:0] abs_gx = gx[10] ? -gx : gx;
    wire [10:0] abs_gy = gy[10] ? -gy : gy;

    wire [10:0] gradient = abs_gx + abs_gy;

    // 限幅输出
    wire [7:0] tedge = (gradient > 255) ? 8'd255 : gradient[7:0];

    always @(posedge i_clk) begin
        o_data <= {tedge, tedge, tedge};
    end

endmodule
