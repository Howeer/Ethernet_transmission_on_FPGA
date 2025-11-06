//数据选择模块
//Author:麝月小兴兴
//Time:2023-11-16

module data_choose
(
    input  wire        i_clk,
    input  wire        i_rst_n,
    input  wire [2:0]  key_choose,

    input  wire [23:0] in0_data,
    input  wire [23:0] in1_data,
    input  wire [23:0] in2_data,
    input  wire [23:0] in3_data,
    input  wire [23:0] in4_data,
    input  wire [23:0] in5_data,

    output reg  [23:0] out_data	 
);

//-------------------------------
// 内部寄存器
//-------------------------------
reg [2:0] data_sel;

//-------------------------------
// 选择逻辑
//-------------------------------
always @(posedge i_clk or negedge i_rst_n) begin
    if(!i_rst_n)
        data_sel <= 3'd0;
    else
        data_sel <= key_choose;
end

always @(*) begin
    case(data_sel)
        3'd0: out_data = in3_data;
        3'd1: out_data = in1_data;
        3'd2: out_data = in0_data;
        3'd3: out_data = in2_data;
        3'd4: out_data = in4_data;
        3'd5: out_data = in5_data;
        default: out_data = in0_data;
    endcase
end

endmodule
