module ecc_secded(
    input  wire [31:0] data_in,    
    input  wire [6:0]  parity_in,  
    output wire [6:0]  parity_out, 
    output wire [31:0] data_out,   
    output wire        single_err, 
    output wire        double_err  
);


    wire [5:0] ham_p;

    assign ham_p[0] = data_in[0]  ^ data_in[1]  ^ data_in[3]  ^ data_in[4]  ^
                      data_in[6]  ^ data_in[8]  ^ data_in[10] ^ data_in[11] ^
                      data_in[13] ^ data_in[15] ^ data_in[17] ^ data_in[19] ^
                      data_in[21] ^ data_in[23] ^ data_in[25] ^ data_in[26] ^
                      data_in[28] ^ data_in[30];

    assign ham_p[1] = data_in[0]  ^ data_in[2]  ^ data_in[3]  ^ data_in[5]  ^
                      data_in[6]  ^ data_in[9]  ^ data_in[10] ^ data_in[12] ^
                      data_in[13] ^ data_in[16] ^ data_in[17] ^ data_in[20] ^
                      data_in[21] ^ data_in[24] ^ data_in[25] ^ data_in[27] ^
                      data_in[28] ^ data_in[31];

    assign ham_p[2] = data_in[1]  ^ data_in[2]  ^ data_in[3]  ^ data_in[7]  ^
                      data_in[8]  ^ data_in[9]  ^ data_in[10] ^ data_in[14] ^
                      data_in[15] ^ data_in[16] ^ data_in[17] ^ data_in[22] ^
                      data_in[23] ^ data_in[24] ^ data_in[25] ^ data_in[29] ^
                      data_in[30] ^ data_in[31];

    assign ham_p[3] = data_in[4]  ^ data_in[5]  ^ data_in[6]  ^ data_in[7]  ^
                      data_in[8]  ^ data_in[9]  ^ data_in[10] ^
                      data_in[18] ^ data_in[19] ^ data_in[20] ^
                      data_in[21] ^ data_in[22] ^ data_in[23] ^
                      data_in[24] ^ data_in[25];

    assign ham_p[4] = data_in[11] ^ data_in[12] ^ data_in[13] ^
                      data_in[14] ^ data_in[15] ^ data_in[16] ^
                      data_in[17] ^ data_in[18] ^ data_in[19] ^
                      data_in[20] ^ data_in[21] ^ data_in[22] ^
                      data_in[23] ^ data_in[24] ^ data_in[25];

    assign ham_p[5] = data_in[26] ^ data_in[27] ^ data_in[28] ^
                      data_in[29] ^ data_in[30] ^ data_in[31];

 

    wire p_overall_calc;
    assign p_overall_calc = (^data_in) ^ (^ham_p);

   
    assign parity_out = {p_overall_calc, ham_p};



    wire [5:0] syndrome;
    assign syndrome = ham_p ^ parity_in[5:0];


    wire p_overall_err;
    assign p_overall_err = p_overall_calc ^ parity_in[6];


    wire syndrome_zero = (syndrome == 6'b0);

   
    assign single_err = p_overall_err;                
    assign double_err = (~p_overall_err) & (~syndrome_zero);


    reg [31:0] error_mask;

    always @(*) begin
        error_mask = 32'b0;

        if (single_err && !syndrome_zero) begin
            case (syndrome)
                6'h03: error_mask[0]  = 1'b1;
                6'h05: error_mask[1]  = 1'b1;
                6'h06: error_mask[2]  = 1'b1;
                6'h07: error_mask[3]  = 1'b1;
                6'h09: error_mask[4]  = 1'b1;
                6'h0A: error_mask[5]  = 1'b1;
                6'h0B: error_mask[6]  = 1'b1;
                6'h0C: error_mask[7]  = 1'b1;
                6'h0D: error_mask[8]  = 1'b1;
                6'h0E: error_mask[9]  = 1'b1;
                6'h0F: error_mask[10] = 1'b1;

                6'h11: error_mask[11] = 1'b1;
                6'h12: error_mask[12] = 1'b1;
                6'h13: error_mask[13] = 1'b1;
                6'h14: error_mask[14] = 1'b1;
                6'h15: error_mask[15] = 1'b1;
                6'h16: error_mask[16] = 1'b1;
                6'h17: error_mask[17] = 1'b1;

                6'h18: error_mask[18] = 1'b1;
                6'h19: error_mask[19] = 1'b1;
                6'h1A: error_mask[20] = 1'b1;
                6'h1B: error_mask[21] = 1'b1;
                6'h1C: error_mask[22] = 1'b1;
                6'h1D: error_mask[23] = 1'b1;
                6'h1E: error_mask[24] = 1'b1;
                6'h1F: error_mask[25] = 1'b1;

                6'h21: error_mask[26] = 1'b1;
                6'h22: error_mask[27] = 1'b1;
                6'h23: error_mask[28] = 1'b1;
                6'h24: error_mask[29] = 1'b1;
                6'h25: error_mask[30] = 1'b1;
                6'h26: error_mask[31] = 1'b1;

                default: begin
                  
                    error_mask = 32'b0;
                end
            endcase
        end
    end

    assign data_out = data_in ^ error_mask;

endmodule