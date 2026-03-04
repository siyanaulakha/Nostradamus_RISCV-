module reg_file #(parameter DATA_WIDTH = 32) (
    input                   clk,
    input                   wr_en,
    input       [4:0]       rd_addr1, rd_addr2, wr_addr,
    input       [DATA_WIDTH-1:0] wr_data,
    input       [2:0]       sig_control,
    output      [DATA_WIDTH-1:0] rd_data1, rd_data2,
    output      [15:0]      regfile_sig,

    output wire single_err_flag,
    output wire double_err_flag
);

    reg [DATA_WIDTH-1:0] reg_file_arr [0:31];
    reg [6:0]            parity_arr   [0:31];

    function [6:0] calc_parity;
        input [31:0] d;
        reg [5:0] h;
        reg p_overall;
        begin
            h[0] = d[0]^d[1]^d[3]^d[4]^d[6]^d[8]^d[10]^d[11]^d[13]^d[15]^d[17]^d[19]^d[21]^d[23]^d[25]^d[26]^d[28]^d[30];
            h[1] = d[0]^d[2]^d[3]^d[5]^d[6]^d[9]^d[10]^d[12]^d[13]^d[16]^d[17]^d[20]^d[21]^d[24]^d[25]^d[27]^d[28]^d[31];
            h[2] = d[1]^d[2]^d[3]^d[7]^d[8]^d[9]^d[10]^d[14]^d[15]^d[16]^d[17]^d[22]^d[23]^d[24]^d[25]^d[29]^d[30]^d[31];
            h[3] = d[4]^d[5]^d[6]^d[7]^d[8]^d[9]^d[10]^d[18]^d[19]^d[20]^d[21]^d[22]^d[23]^d[24]^d[25];
            h[4] = d[11]^d[12]^d[13]^d[14]^d[15]^d[16]^d[17]^d[18]^d[19]^d[20]^d[21]^d[22]^d[23]^d[24]^d[25];
            h[5] = d[26]^d[27]^d[28]^d[29]^d[30]^d[31];

            p_overall = (^d) ^ (^h);
            calc_parity = {p_overall, h};
        end
    endfunction

    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1) begin
            reg_file_arr[i] = {DATA_WIDTH{1'b0}};
            parity_arr[i]   = calc_parity(32'b0);
        end
    end

    always @(posedge clk) begin
        if (wr_en && (wr_addr != 5'd0)) begin
            reg_file_arr[wr_addr] <= wr_data;
            parity_arr[wr_addr]   <= calc_parity(wr_data);
        end
    end

    wire [31:0] raw_r1_data   = reg_file_arr[rd_addr1];
    wire [31:0] raw_r2_data   = reg_file_arr[rd_addr2];
    wire [6:0]  raw_r1_parity = parity_arr[rd_addr1];
    wire [6:0]  raw_r2_parity = parity_arr[rd_addr2];

    wire [31:0] corr_r1_data;
    wire [31:0] corr_r2_data;

    wire rf_r1_single_err, rf_r1_double_err;
    wire rf_r2_single_err, rf_r2_double_err;

    ecc_secded rf_dec_r1 (
        .data_in    (raw_r1_data),
        .parity_in  (raw_r1_parity),
        .parity_out (),
        .data_out   (corr_r1_data),
        .single_err (rf_r1_single_err),
        .double_err (rf_r1_double_err)
    );

    ecc_secded rf_dec_r2 (
        .data_in    (raw_r2_data),
        .parity_in  (raw_r2_parity),
        .parity_out (),
        .data_out   (corr_r2_data),
        .single_err (rf_r2_single_err),
        .double_err (rf_r2_double_err)
    );

    wire bypass_r1 = (wr_en && (wr_addr != 5'd0) && (rd_addr1 == wr_addr));
    wire bypass_r2 = (wr_en && (wr_addr != 5'd0) && (rd_addr2 == wr_addr));

    assign rd_data1 = (rd_addr1 == 5'd0) ? 32'b0 :
                      (bypass_r1)        ? wr_data :
                                           corr_r1_data;

    assign rd_data2 = (rd_addr2 == 5'd0) ? 32'b0 :
                      (bypass_r2)        ? wr_data :
                                           corr_r2_data;

    wire [4:0] rd_addr2_f, rd_addr1_f;
    assign rd_addr2_f = sig_control[1] ? rd_addr2 : 5'b0;
    assign rd_addr1_f = sig_control[0] ? rd_addr1 : 5'b0;

    assign regfile_sig = {6'b0, rd_addr2_f, rd_addr1_f};

    wire r1_valid = (rd_addr1 != 5'd0) && !bypass_r1;
    wire r2_valid = (rd_addr2 != 5'd0) && !bypass_r2;

    assign single_err_flag = (r1_valid && rf_r1_single_err) ||
                             (r2_valid && rf_r2_single_err);

    assign double_err_flag = (r1_valid && rf_r1_double_err) ||
                             (r2_valid && rf_r2_double_err);

endmodule
