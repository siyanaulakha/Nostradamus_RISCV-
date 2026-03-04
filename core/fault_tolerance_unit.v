module fault_tolerance_unit(
    input         pc4_addr_err_flag,
    input         imem_S_err_flag, imem_D_err_flag,
    input         dmem_S_err_flag, dmem_D_err_flag,
    input         rf_S_err_flag,   rf_D_err_flag,
    input         alu_err_flag,
    input         auipc_addr_err_flag,

    input  [3:0]  alu_sig,
    input  [31:0] PCE,
    input  [31:0] InstrE,

    input  [1:0]  PCControl,
    input  [31:0] instrD,
    input  [31:0] PCD,
    input  [2:0]  sig_control,
    input  [4:0]  decode_stage_sig,

    output reg    FT_StallPC,
    output reg    FT_FlushPC,
    output reg    FT_StallF,
    output reg    FT_FlushF,
    output reg    FT_StallD,
    output reg    FT_FlushD,
    output reg    FT_FlushMW,
    output reg    FT_PCControl,
    output [31:0] PC_FT_Recall,
    output        decode_stage_upset_o,

    output        execute_valid_o,
    output        execute_stage_upset_o,

    output        exec_sig_mismatch_o
);

    wire decode_stage_upset;
    wire exec_sig_mismatch;

    expectation_unit EU(
        .instrD             (instrD),
        .sig_control        (sig_control),
        .decode_stage_sig   (decode_stage_sig),
        .decode_stage_upset (decode_stage_upset),

        .InstrE             (InstrE),
        .PCE                (PCE),
        .alu_sig            (alu_sig),
        .exec_sig_mismatch  (exec_sig_mismatch)
    );

    assign decode_stage_upset_o  = decode_stage_upset;
    assign exec_sig_mismatch_o   = exec_sig_mismatch;

    wire hazard_is_recall;
    assign hazard_is_recall = (PCControl == 2'b10);

    wire instrE_known;
    assign instrE_known = ~(^InstrE === 1'bx);

    wire execute_valid;
    assign execute_valid = instrE_known && (InstrE != 32'h00000000);

    wire execute_stage_upset;
    assign execute_stage_upset =
        execute_valid && (
            (alu_err_flag        === 1'b1) ||
            (auipc_addr_err_flag === 1'b1) ||
            (exec_sig_mismatch   === 1'b1)
        );

    assign execute_valid_o       = execute_valid;
    assign execute_stage_upset_o = execute_stage_upset;

    assign PC_FT_Recall = execute_stage_upset ? PCE : PCD;

    wire decode_or_other_upset;
    assign decode_or_other_upset =
        (decode_stage_upset === 1'b1) ||
        (pc4_addr_err_flag  === 1'b1) ||
        (imem_S_err_flag    === 1'b1) || (imem_D_err_flag === 1'b1) ||
        (dmem_S_err_flag    === 1'b1) || (dmem_D_err_flag === 1'b1) ||
        (rf_S_err_flag      === 1'b1) || (rf_D_err_flag   === 1'b1);

    always @(*) begin
        FT_StallPC   = 1'b0;
        FT_StallF    = 1'b0;
        FT_StallD    = 1'b0;
        FT_FlushMW   = 1'b0;

        FT_FlushPC   = 1'b0;
        FT_FlushF    = 1'b0;
        FT_FlushD    = 1'b0;

        FT_PCControl = 1'b0;

        if (execute_stage_upset) begin
            FT_FlushF    = 1'b1;
            FT_FlushD    = 1'b1;
            FT_FlushMW   = 1'b1;
            FT_PCControl = 1'b1;
        end
        else if (decode_or_other_upset) begin
            FT_FlushF  = 1'b1;
            FT_FlushD  = 1'b1;

            if ((decode_stage_upset === 1'b1) && !hazard_is_recall) begin
                FT_PCControl = 1'b1;
            end
        end
    end

endmodule
