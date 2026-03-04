module expectation_unit(
    input  [31:0] instrD,
    input  [2:0]  sig_control,
    input  [4:0]  decode_stage_sig,
    output        decode_stage_upset,

    input  [31:0] InstrE,
    input  [31:0] PCE,
    input  [3:0]  alu_sig,
    output        exec_sig_mismatch
);

    // ---------------- DECODE STAGE EXPECTATION ----------------
    wire [4:0] rd_addr1;
    wire [4:0] rd_addr2;

    assign rd_addr1 = instrD[19:15];
    assign rd_addr2 = instrD[24:20];

    wire [4:0] rd_addr2_f;
    wire [4:0] rd_addr1_f;

    assign rd_addr2_f = sig_control[1] ? rd_addr2 : 5'b0;
    assign rd_addr1_f = sig_control[0] ? rd_addr1 : 5'b0;

    reg [1:0] imm_sig_pred;
    always @(*) begin
        case (instrD[6:0])
            7'b0100011: imm_sig_pred = 2'b01;
            7'b1100011: imm_sig_pred = 2'b10;
            7'b1101111: imm_sig_pred = 2'b11;
            default:    imm_sig_pred = 2'b00;
        endcase
    end

    wire [15:0] regfile_sig_pred;
    assign regfile_sig_pred = {6'b0, rd_addr2_f, rd_addr1_f};

    wire [4:0] predicted_sig;

    crc_generator_5 Decode_crc_pred (
        .regfile_sig(regfile_sig_pred),
        .imm_sig    (imm_sig_pred),
        .s_bit      (predicted_sig)
    );

    assign decode_stage_upset = (predicted_sig != decode_stage_sig);

    // ---------------- EXECUTE STAGE EXPECTATION ----------------
    wire instrE_known;
    assign instrE_known = ~(^InstrE === 1'bx);

    wire [6:0] opE;
    wire [2:0] f3E;
    wire [6:0] f7E;

    assign opE = InstrE[6:0];
    assign f3E = InstrE[14:12];
    assign f7E = InstrE[31:25];

    wire exec_alu_check_en;
    assign exec_alu_check_en =
        (opE == 7'b0110011) ||
        (opE == 7'b0010011) ||
        (opE == 7'b0000011) ||
        (opE == 7'b0100011) ||
        (opE == 7'b1100011) ||
        (opE == 7'b1100111);

    wire exec_valid_local;
    assign exec_valid_local =
        instrE_known &&
        (InstrE != 32'h00000000) &&
        exec_alu_check_en;

    reg [3:0] alu_sig_pred;
    always @(*) begin
        alu_sig_pred = 4'b0000;

        case (opE)
            7'b0110011: begin
                case (f3E)
                    3'b000: alu_sig_pred = (f7E[5] ? 4'b0001 : 4'b0000);
                    3'b001: alu_sig_pred = 4'b0111;
                    3'b010: alu_sig_pred = 4'b0101;
                    3'b011: alu_sig_pred = 4'b1001;
                    3'b100: alu_sig_pred = 4'b0100;
                    3'b101: alu_sig_pred = (f7E[5] ? 4'b1000 : 4'b0110);
                    3'b110: alu_sig_pred = 4'b0011;
                    3'b111: alu_sig_pred = 4'b0010;
                    default: alu_sig_pred = 4'b0000;
                endcase
            end

            7'b0010011: begin
                case (f3E)
                    3'b000: alu_sig_pred = 4'b0000;
                    3'b001: alu_sig_pred = 4'b0111;
                    3'b010: alu_sig_pred = 4'b0101;
                    3'b011: alu_sig_pred = 4'b1001;
                    3'b100: alu_sig_pred = 4'b0100;
                    3'b101: alu_sig_pred = (f7E[5] ? 4'b1000 : 4'b0110);
                    3'b110: alu_sig_pred = 4'b0011;
                    3'b111: alu_sig_pred = 4'b0010;
                    default: alu_sig_pred = 4'b0000;
                endcase
            end

            7'b0000011: alu_sig_pred = 4'b0000;
            7'b0100011: alu_sig_pred = 4'b0000;
            7'b1100111: alu_sig_pred = 4'b0000;
            7'b1100011: alu_sig_pred = 4'b0001;

            default:    alu_sig_pred = 4'b0000;
        endcase
    end

    wire alu_sig_known;
    assign alu_sig_known = ~(^alu_sig === 1'bx);

    assign exec_sig_mismatch =
        exec_valid_local &&
        alu_sig_known &&
        (alu_sig_pred !== alu_sig);

endmodule
