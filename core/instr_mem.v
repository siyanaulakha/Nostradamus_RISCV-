module instr_mem #(parameter DATA_WIDTH = 32, ADDR_WIDTH = 32, MEM_SIZE = 512) (
    input  wire [ADDR_WIDTH-1:0] instr_addr,
    output wire [DATA_WIDTH-1:0] instr,
    output wire single_err_flag,
    output wire double_err_flag
);

    reg [DATA_WIDTH-1:0] instr_ram  [0:MEM_SIZE-1];
    reg [6:0]            parity_ram [0:MEM_SIZE-1];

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
        for (i = 0; i < MEM_SIZE; i = i + 1) begin
            instr_ram[i]  = 32'h00000013;
            parity_ram[i] = calc_parity(32'h00000013);
        end

        $readmemh("rv32i_test.hex", instr_ram);

        for (i = 0; i < MEM_SIZE; i = i + 1) begin
            parity_ram[i] = calc_parity(instr_ram[i]);
        end
    end

    localparam WORD_ADDR_WIDTH = $clog2(MEM_SIZE);
    wire [WORD_ADDR_WIDTH-1:0] word_addr =
        instr_addr[2 + WORD_ADDR_WIDTH - 1 : 2];

    wire [31:0] raw_instr;
    wire [6:0]  stored_parity;

    assign raw_instr     = instr_ram[word_addr];
    assign stored_parity = parity_ram[word_addr];

    ecc_secded decoder_inst (
        .data_in    (raw_instr),
        .parity_in  (stored_parity),
        .parity_out (),
        .data_out   (instr),
        .single_err (single_err_flag),
        .double_err (double_err_flag)
    );

endmodule
