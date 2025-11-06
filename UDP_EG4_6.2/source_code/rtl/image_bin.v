module image_bin (
    input               i_clk,
    input               i_rst_n,
    input       [23:0]  i_data,      // 输入灰度或边缘图
    output  reg [23:0]  o_data       // 二值化输出
);
parameter THRESHOLD = 128;
wire [7:0] gray = i_data[7:0];
wire [7:0] bin  = (gray > THRESHOLD) ? 8'd255 : 8'd0;

    always @(posedge i_clk or negedge i_rst_n) begin
        if(!i_rst_n)
            o_data <= 24'd0;
        else
            o_data <= {bin, bin, bin};
    end
endmodule
