module data_mem #(parameter DATA_WIDTH = 32,
                  parameter ADDR_WIDTH = 32,
                  parameter MEM_SIZE   = 64) (
    input                    clk,
    input                    wr_en,
    input      [2:0]         funct3,
    input      [ADDR_WIDTH-1:0] wr_addr,
    input      [DATA_WIDTH-1:0] wr_data,
    output reg [DATA_WIDTH-1:0] rd_data_mem,

    output wire               single_err_flag,
    output wire               double_err_flag
);

assign single_err_flag = dec_single_err;
assign double_err_flag = dec_double_err;

    reg [38:0] data_ram [0:MEM_SIZE-1];

    localparam WORD_ADDR_WIDTH = $clog2(MEM_SIZE);
    wire [WORD_ADDR_WIDTH-1:0] word_addr =
        wr_addr[2 + WORD_ADDR_WIDTH - 1 : 2];

    wire [31:0] raw_read_data = data_ram[word_addr][31:0];
    wire [6:0]  stored_parity = data_ram[word_addr][38:32];

    wire [31:0] dec_data_out;
    wire [6:0]  dec_parity_out;
    wire        dec_single_err;
    wire        dec_double_err;

    reg [31:0] final_write_data;
    reg [31:0] current_mem_data;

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

    ecc_secded decoder_inst (
        .data_in    (raw_read_data),
        .parity_in  (stored_parity),
        .parity_out (dec_parity_out),
        .data_out   (dec_data_out),
        .single_err (dec_single_err),
        .double_err (dec_double_err)
    );

    integer i;
    initial begin
        for (i = 0; i < MEM_SIZE; i = i + 1) begin
            data_ram[i] = 39'b0;
        end
    end

    always @(posedge clk) begin
        if (wr_en) begin
            current_mem_data = dec_data_out;

            case (funct3)
                3'b000: begin
                    final_write_data = current_mem_data;
                    case (wr_addr[1:0])
                        2'b00: final_write_data[ 7: 0] = wr_data[7:0];
                        2'b01: final_write_data[15: 8] = wr_data[7:0];
                        2'b10: final_write_data[23:16] = wr_data[7:0];
                        2'b11: final_write_data[31:24] = wr_data[7:0];
                    endcase
                end

                3'b001: begin
                    final_write_data = current_mem_data;
                    case (wr_addr[1:0])
                        2'b00: final_write_data[15: 0] = wr_data[15:0];
                        2'b10: final_write_data[31:16] = wr_data[15:0];
                        default: ;
                    endcase
                end

                3'b010: begin
                    final_write_data = wr_data;
                end

                default: begin
                    final_write_data = wr_data;
                end
            endcase

            data_ram[word_addr] <= {calc_parity(final_write_data), final_write_data};
        end
    end

    always @(*) begin
        case (funct3)
            3'b000: begin
                case (wr_addr[1:0])
                    2'b00: rd_data_mem = {{24{dec_data_out[ 7]}}, dec_data_out[ 7: 0]};
                    2'b01: rd_data_mem = {{24{dec_data_out[15]}}, dec_data_out[15: 8]};
                    2'b10: rd_data_mem = {{24{dec_data_out[23]}}, dec_data_out[23:16]};
                    2'b11: rd_data_mem = {{24{dec_data_out[31]}}, dec_data_out[31:24]};
                endcase
            end

            3'b001: begin
                case (wr_addr[1:0])
                    2'b00: rd_data_mem = {{16{dec_data_out[15]}}, dec_data_out[15: 0]};
                    2'b10: rd_data_mem = {{16{dec_data_out[31]}}, dec_data_out[31:16]};
                    default: rd_data_mem = 32'bx;
                endcase
            end

            3'b010: rd_data_mem = dec_data_out;

            3'b100: begin
                case (wr_addr[1:0])
                    2'b00: rd_data_mem = {24'b0, dec_data_out[ 7: 0]};
                    2'b01: rd_data_mem = {24'b0, dec_data_out[15: 8]};
                    2'b10: rd_data_mem = {24'b0, dec_data_out[23:16]};
                    2'b11: rd_data_mem = {24'b0, dec_data_out[31:24]};
                endcase
            end

            3'b101: begin
                case (wr_addr[1:0])
                    2'b00: rd_data_mem = {16'b0, dec_data_out[15: 0]};
                    2'b10: rd_data_mem = {16'b0, dec_data_out[31:16]};
                    default: rd_data_mem = 32'bx;
                endcase
            end

            default: rd_data_mem = 32'bx;
        endcase
    end

endmodule
