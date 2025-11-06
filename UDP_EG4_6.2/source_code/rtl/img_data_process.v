module img_data_process
#(
    parameter  CMOS_H_PIXEL = 11'd640,  // 水平像素数（如640）
    parameter  CMOS_V_PIXEL = 11'd480   // 垂直像素数（如480）
)
(
    input                 clk            ,  // 时钟（建议与像素数据时钟同步）
    input                 rst_n          ,  // 复位（低电平有效）
    input        [15:0]   img_data       ,  // 输入16位RGB565像素数据
    input                 img_data_valid ,  // 输入像素数据有效信号（高电平有效）
    
    output reg   [31:0]   processed_data ,  // 输出处理后的32位数据（帧头或拼接的像素）
    output reg            data_valid        // 输出数据有效信号（高电平表示processed_data有效）
);

// 局部参数定义
localparam  IMG_FRAME_HEAD = 32'hf0_5a_a5_0f;  // 帧头（标识一帧开始）
localparam  TOTAL_PIXELS  = CMOS_H_PIXEL * CMOS_V_PIXEL; // 一帧总像素数（640×480=307200）

// 寄存器定义
reg    [10:0]   img_h_cnt      ;  // 水平像素计数器（一行内的像素计数）
reg    [10:0]   img_v_cnt      ;  // 垂直行计数器（一帧内的行数计数）
reg             wr_sw          ;  // 拼接标志（0：寄存第一个16位，1：拼接成32位）
reg    [15:0]   img_data_t     ;  // 暂存第一个16位像素，用于拼接
reg             frame_head_sent;  // 帧头已发送标志（避免一帧内重复发帧头）
reg    [18:0]   img_pixel_cnt  ;  // 总像素计数器（统计一帧内的像素数，范围0~307199）

//*****************************************************
//**                    主逻辑
//*****************************************************

// 垂直行计数器（统计当前是第几行）
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        img_v_cnt <= 11'd0;
    end else if(img_pixel_cnt == 19'd0) begin  // 新帧开始（总像素计数为0），重置行计数
        img_v_cnt <= 11'd0;
    end else if(img_h_cnt == CMOS_H_PIXEL - 1'b1 && img_data_valid) begin
        // 一行像素处理完成，行计数+1（超出总行数后重置）
        img_v_cnt <= (img_v_cnt == CMOS_V_PIXEL - 1'b1) ? 11'd0 : img_v_cnt + 11'd1;
    end
end

// 水平像素计数器（统计一行内的像素数）
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        img_h_cnt <= 11'd0;
    end else if(!img_data_valid) begin  // 数据无效时重置
        img_h_cnt <= 11'd0;
    end else begin
        // 数据有效时，每处理一个像素+1（超出水平像素数后重置）
        img_h_cnt <= (img_h_cnt == CMOS_H_PIXEL - 1'b1) ? 11'd0 : img_h_cnt + 11'd1;
    end
end

// 总像素计数器（统计一帧内的像素数，用于触发帧头和帧重置）
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        img_pixel_cnt <= 19'd0;
    end else if(img_data_valid) begin
        if(img_pixel_cnt == TOTAL_PIXELS - 1'b1) begin  // 一帧像素数达到，重置为0
            img_pixel_cnt <= 19'd0;
        end else begin
            img_pixel_cnt <= img_pixel_cnt + 1'b1;
        end
    end
end

// 帧头发送控制（仅在每一帧的第一个像素前发送一次）
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        frame_head_sent <= 1'b0;
    end else if(img_pixel_cnt == 19'd0) begin  // 新帧开始（总像素计数为0），允许发送帧头
        frame_head_sent <= 1'b0;
    end else if(data_valid && processed_data == IMG_FRAME_HEAD) begin
        // 帧头已发送，禁止重复发送
        frame_head_sent <= 1'b1;
    end
end

// 核心数据处理：添加帧头 + 16位→32位拼接
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        processed_data <= 32'd0;
        data_valid     <= 1'b0;
        wr_sw          <= 1'b0;
        img_data_t     <= 16'd0;
    end else begin
        // 默认无效，仅在处理数据时有效
        data_valid <= 1'b0;
        
        // 当输入像素数据有效时，开始处理
        if(img_data_valid) begin
            // 一帧的第一个像素，且帧头未发送：优先发送帧头
            if(img_pixel_cnt == 19'd0 && !frame_head_sent) begin
                processed_data <= IMG_FRAME_HEAD;  // 输出帧头
                data_valid     <= 1'b1;            // 帧头有效
            end else begin
                // 普通像素处理：两个16位拼接成32位
                if(wr_sw == 1'b0) begin
                    // 寄存第一个16位像素，不输出
                    img_data_t <= img_data;
                    wr_sw      <= 1'b1;  // 下次拼接
                end else begin
                    // 拼接两个16位像素（前一个寄存的 + 当前的）
                    processed_data <= {img_data_t, img_data};  // 高16位=前一个像素，低16位=当前像素
                    data_valid     <= 1'b1;                    // 拼接后的数据有效
                    wr_sw          <= 1'b0;                    // 重置拼接标志，准备下一组
                end
            end
        end
    end
end

endmodule