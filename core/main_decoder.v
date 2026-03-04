// main_decoder.v - logic for main decoder

module main_decoder (
    input  [6:0] op,
    input  [2:0] funct3,
    input        Zero, ALUR31,        // Zero: result from SUB, ALUR31: sign bit of result
    output [1:0] ResultSrc,
    output       MemWrite, Branch, ALUSrc,
    output       RegWrite, Jump, Jalr,
    output [1:0] ImmSrc,
    output [1:0] ALUOp,
    output reg [2:0] sig_control
    
);

reg [10:0] controls;
reg TakeBranch;
reg ALUUnsigned;  

always @(*) begin
    TakeBranch = 0;
    ALUUnsigned = 0;  
    casez (op)
        // RegWrite_ImmSrc_ALUSrc_MemWrite_ResultSrc_ALUOp_Jump_Jalr
        7'b0000011: controls = 11'b1_00_1_0_01_00_0_0; // lw
        7'b0100011: controls = 11'b0_01_1_1_00_00_0_0; // sw
        7'b0110011: controls = 11'b1_00_0_0_00_10_0_0; // R-type
        7'b1100011: begin // Branch instructions
            controls = 11'b0_10_0_0_00_01_0_0;
            TakeBranch = 1;
        end
        7'b0010011: controls = 11'b1_00_1_0_00_10_0_0; // I-type ALU
        7'b1101111: controls = 11'b1_11_0_0_10_00_1_0; // jal
        7'b1100111: controls = 11'b1_00_1_0_10_00_0_1; // jalr
        7'b0?10111: controls = 11'b1_00_x_0_11_xx_0_0; // lui or auipc
        default:    controls = 11'b0_00_0_0_00_00_0_0;  // ???
    endcase
    
    case (op) 
    7'b0110011: sig_control = 3'b111; //R-type
    7'b0100011: sig_control = 3'b011; // S-type
    7'b1100011: sig_control = 3'b011; //B-type
    7'b1101111: sig_control = 3'b100;  //J-type
    7'b0110111: sig_control = 3'b100;  // U-type
    7'b0000011: sig_control = 3'b101;  // I-type    
    7'b0010011: sig_control = 3'b101;  // I-type alu 
    
    endcase
    
end




assign Branch = TakeBranch;
assign {RegWrite, ImmSrc, ALUSrc, MemWrite, ResultSrc, ALUOp, Jump, Jalr} = controls;

endmodule   
