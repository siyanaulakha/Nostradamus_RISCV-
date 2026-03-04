// imm_extend.v - logic for sign extension
module imm_extend (
    input  [31:7]     instr,
    input  [ 1:0]     immsrc,
    output reg [31:0] immext,
    output reg [1:0]  imm_sig
);

always @(*) begin
    case (immsrc)
        // I-type
        2'b00: begin
            immext = {{20{instr[31]}}, instr[31:20]};
            imm_sig = immsrc;
        end
        // S-type 
        2'b01: begin
            immext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            imm_sig = immsrc;
        end
        // B-type 
        2'b10: begin
            immext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
            imm_sig = immsrc;
        end
        // J-type 
        2'b11: begin
            immext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
            imm_sig = immsrc;
        end
        default: begin
            immext = 32'bx;
            imm_sig = 2'bxx;
        end
    endcase
end

endmodule
