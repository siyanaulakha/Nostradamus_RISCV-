module datapath(
    input         clk, reset,
    input [1:0]   ResultSrc,
    input         PCSrc, ALUSrc,
    input         RegWrite,
    input [1:0]   ImmSrc,
    input [3:0]   ALUControl,
    input         Jalr, Jump, Branch,
    input         MemWrite,
    input [2:0]   sig_control,
    output        Zero, ALUR31,
    output [31:0] PC,
    input  [31:0] Instr,
    output [31:0] Mem_WrAddr, Mem_WrData,
    input  [31:0] ReadData,
    output [31:0] InstrD,
    output [31:0] InstrMW,
    output        MemWriteMW,
    output [31:0] Result,
    input         imem_S_err_flag, imem_D_err_flag,
    input         dmem_S_err_flag, dmem_D_err_flag
);

wire [31:0] PCNext, PCJalr, PCPlus4, PCTarget, AuiPC, LauiPC;
wire [31:0] ImmExt, SrcA, SrcB, WriteData, ALUResult;

// ---------------- DECODE STAGE WIRES ----------------
wire [31:0] PCD, PC4D, ImmExtD, RD1D, RD2D;
wire [4:0]  RdD;
wire [1:0]  PCControl;
wire        StallD;
wire [15:0] regfile_sig;
wire [1:0]  imm_sig_raw;
wire [1:0]  imm_sig;
wire        rf_S_err_flag, rf_D_err_flag;
wire [4:0]  decode_stage_sig;

// ---------------- EXECUTE STAGE WIRES ----------------
wire [31:0] PCE, PC4E, ImmExtE, RD1E, RD2E, RD2EF, SrcBE, PCTargetE, InstrE, PCRecall;
wire [4:0]  RdE, RS1E, RS2E;
wire        RegWriteE;
wire [1:0]  ResultSrcE;
wire [3:0]  ALUControlE;
wire        ALUSrcE;
wire [1:0]  PCSrcE;
wire        JumpE, jalrE;
wire        err_flag_alu, err_flag_pcT_addr;
wire [3:0]  alu_sig;

// ---------------- MEM/WB WIRES ----------------
wire         RegWriteMW;
wire [1:0]   ResultSrcMW;
wire [31:0]  ALUResultMW, PCMW;
wire [31:0]  LauiPCMW;
wire [31:0]  RD2MW;
wire [4:0]   RdMW;
wire [31:0]  PC4MW;

wire [1:0]   ResultSrcWB;
wire [31:0]  ALUResultWB;
wire [31:0]  ReadDataWB;
wire [4:0]   RdWB;
wire [31:0]  PC4WB, LauiPCWB, PCWB;

// ---------------- FT WIRES ----------------
wire [31:0] PC_FT_Recall;
wire        FT_PCControl;
wire [31:0] FT_PC;
wire        decode_stage_upset;
wire        auipc_err_flag;
wire        ft_execute_valid;
wire        ft_execute_stage_upset;

wire [3:0]  alu_sig_to_ft;
wire        exec_sig_mismatch_dbg;

// ---------------- HAZARD WIRES ----------------
wire [1:0]  ForwardAE, ForwardBE;
wire        StallPC, StallF, FlushD, FlushF;

// ===================== DEBUG PRINTS (NO FT DISPLAYS) =====================
always @(posedge clk) begin
    $display("IF Stage: PC = %h, Instr = %h", PC, Instr);

    // ---- PC MUX #1: pcmux ----
    $display("PCMUX: sel(PCControl)=%b | in0 PCPlus4=%h | in1 PCTarget=%h | in2 PCRecall=%h || out PCNext=%h",
             PCControl, PCPlus4, PCTarget, PCRecall, PCNext);

    // ---- PC MUX #2: jalrmux ----
    $display("JALRMUX: sel(jalrE)=%b | in0 PCNext=%h | in1 ALUResult=%h || out PCJalr=%h",
             jalrE, PCNext, ALUResult, PCJalr);

    // ---- PC MUX #3: FTPC_MUX (printed but no other FT info) ----
    $display("FTPC_MUX: sel(FT_PCControl)=%b | in0 PCJalr=%h | in1 PC_FT_Recall=%h || out FT_PC=%h",
             FT_PCControl, PCJalr, PC_FT_Recall, FT_PC);

    // ---- Pipeline stage snapshots (no FT signals) ----
    $display("DE Stage: PCD=%h InstrD=%h | StallD=%b FlushD=%b",
             PCD, InstrD, StallD, FlushD);

    $display("E Stage: PCE=%h InstrE=%h | ALUControlE=%h | SrcA=%h SrcB=%h | ALUResult=%h Zero=%b ALUR31=%b",
             PCE, InstrE, ALUControlE, SrcA, SrcB, ALUResult, Zero, ALUR31);

    $display("MEM Stage: PCMW=%h | MemWriteMW=%b | WrAddr=%h WrData=%h",
             PCMW, MemWriteMW, ALUResultMW, RD2MW);

    $display("WB Stage: PCWB=%h | Result=%h | RdWB=%h | RegWriteWB=%b",
             PCWB, Result, RdWB, RegWriteWB);

    $display("");
end
// =======================================================


// next PC logic
mux3 #(32)     pcmux(PCPlus4, PCTarget, PCRecall, PCControl, PCNext);
mux2 #(32)     jalrmux(PCNext, ALUResult, jalrE, PCJalr);
mux2 #(32)     FTPC_MUX(PCJalr, PC_FT_Recall, FT_PCControl, FT_PC);

reset_ff #(32) pcreg(
    .clk  (clk),
    .rst  (reset),
    .stall(StallPC | FT_StallPC),
    .flush(FT_FlushPC),
    .d    (FT_PC),
    .q    (PC)
);

adder pcadd4(PC, 32'd4, PCPlus4, pc4_addr_err_flag);

IF_PL_REG IF_reg (
    .clk       (clk),
    .reset     (reset),
    .Instr     (Instr),
    .PC_in     (PC),
    .PC4_in    (PCPlus4),
    .Stall     (StallF),
    .Flush     (FlushF),
    .FT_StallF (FT_StallF),
    .FT_FlushF (FT_FlushF),
    .InstrF    (InstrD),
    .PCF       (PCD),
    .PC4_out   (PC4D)
);

reg_file rf (
    clk, RegWriteWB,
    InstrD[19:15], InstrD[24:20],
    RdWB, Result,
    sig_control,
    RD1D, RD2D,
    regfile_sig,
    rf_S_err_flag, rf_D_err_flag
);

imm_extend ext (InstrD[31:7], ImmSrc, ImmExt, imm_sig_raw);

// ===================== Fault Injection: IMM_SIG (N-th hit on target PCD) =====================
parameter FI_IMM_SIG_ENABLE           = 1;
parameter [31:0] FI_TARGET_PCD        = 32'h00000090;
parameter [1:0]  FI_IMM_XOR           = 2'b01;
parameter integer FI_HIT_COUNT_TARGET = 2;

reg        fi_done;
reg        imm_sig_fi_pulse;
integer    fi_hit_count;

wire fi_hit_event;
assign fi_hit_event =
    (PCD == FI_TARGET_PCD) &&
    !StallD &&
    !FlushD &&
    !StallF &&
    !FlushF &&
    !FT_FlushD &&
    !FT_FlushF;

wire fi_fire;
assign fi_fire = FI_IMM_SIG_ENABLE &&
                 !fi_done &&
                 fi_hit_event &&
                 (fi_hit_count == FI_HIT_COUNT_TARGET);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        fi_done          <= 1'b0;
        imm_sig_fi_pulse <= 1'b0;
        fi_hit_count     <= 0;
    end else begin
        imm_sig_fi_pulse <= 1'b0;

        if (!fi_done && fi_hit_event) begin
            fi_hit_count <= fi_hit_count + 1;
        end

        if (fi_fire) begin
            imm_sig_fi_pulse <= 1'b1;
            fi_done          <= 1'b1;
        end
    end
end

assign imm_sig = imm_sig_fi_pulse ? (imm_sig_raw ^ FI_IMM_XOR) : imm_sig_raw;
// ============================================================================================

adder pcaddbranch(PCD, ImmExt, PCTarget, pcbranch_addr_err);

crc_generator_5 decode_crc(regfile_sig, imm_sig, decode_stage_sig);

DE_PL_REG DE_reg(
    .clk        (clk),
    .reset      (reset),
    .Flush      (FlushD),
    .StallD     (StallD),
    .FT_StallD  (FT_StallD),
    .FT_FlushD  (FT_FlushD),
    .ResultSrcD (ResultSrc),
    .ALUSrcD    (ALUSrc),
    .RegWriteD  (RegWrite),
    .ALUControlD(ALUControl),
    .MemWriteD  (MemWrite),
    .RD1D       (RD1D),
    .RD2D       (RD2D),
    .PCD        (PCD),
    .PCTargetD  (PCTarget),
    .RdD        (InstrD[11:7]),
    .RS1D       (InstrD[19:15]),
    .RS2D       (InstrD[24:20]),
    .ImmExtD    (ImmExt),
    .InstrD     (InstrD),
    .PC4D       (PC4D),
    .Jump       (Jump),
    .Branch     (Branch),
    .jalr       (Jalr),
    .RegWriteE  (RegWriteE),
    .ResultSrcE (ResultSrcE),
    .MemWriteE  (MemWriteE),
    .ALUControlE(ALUControlE),
    .ALUSrcE    (ALUSrcE),
    .RD1E       (RD1E),
    .RD2E       (RD2E),
    .PCE        (PCE),
    .PCTargetE  (PCTargetE),
    .RdE        (RdE),
    .RS1E       (RS1E),
    .RS2E       (RS2E),
    .ImmExtE    (ImmExtE),
    .InstrE     (InstrE),
    .PC4E       (PC4E),
    .JumpE      (JumpE),
    .BranchE    (BranchE),
    .jalrE      (jalrE)
);

// FORWARDING ALU LOGIC
mux3 #(32) SrcAForward(RD1E, Result, ALUResultMW, ForwardAE, SrcA);
mux3 #(32) SrcBForward(RD2E, Result, ALUResultMW, ForwardBE, RD2EF);

// ALU logic
mux2 #(32) srcbmux(RD2EF, ImmExtE, ALUSrcE, SrcB);
alu        alu (SrcA, SrcB, ALUControlE, ALUResult, Zero, err_flag_alu, alu_sig);

// ===================== Fault Injection: ALU_SIG (N-th hit on target PCE) =====================
parameter FI_ALU_SIG_ENABLE            = 1;
parameter [31:0] FI_TARGET_PCE         = 32'h000000ac;
parameter [3:0]  FI_ALU_SIG_XOR         = 4'b0001;
parameter integer FI_ALU_HIT_COUNT_TGT  = 1;

reg     fi_alu_done;
reg     alu_sig_fi_pulse;
integer fi_alu_hit_count;

wire fi_alu_hit_event;
assign fi_alu_hit_event =
    (PCE == FI_TARGET_PCE) &&
    (InstrE != 32'h00000000) &&
    !FT_FlushD &&
    !FT_FlushF;

wire fi_alu_fire;
assign fi_alu_fire = FI_ALU_SIG_ENABLE &&
                     !fi_alu_done &&
                     fi_alu_hit_event &&
                     (fi_alu_hit_count == FI_ALU_HIT_COUNT_TGT);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        fi_alu_done       <= 1'b0;
        alu_sig_fi_pulse  <= 1'b0;
        fi_alu_hit_count  <= 0;
    end else begin
        alu_sig_fi_pulse <= 1'b0;

        if (!fi_alu_done && fi_alu_hit_event) begin
            fi_alu_hit_count <= fi_alu_hit_count + 1;
        end

        if (fi_alu_fire) begin
            alu_sig_fi_pulse <= 1'b1;
            fi_alu_done      <= 1'b1;
        end
    end
end

assign alu_sig_to_ft = alu_sig_fi_pulse ? (alu_sig ^ FI_ALU_SIG_XOR) : alu_sig;
// =============================================================================================

adder #(32) auipcadder({InstrE[31:12],12'b0}, PCE, AuiPC, auipc_err_flag);
mux2 #(32)  LauiPCmux(AuiPC, {InstrE[31:12], 12'b0}, InstrE[5], LauiPC);

assign ALUR31 = ALUResult[31];

reg TakeBranchE;
always @(*) begin
    case (InstrE[14:12])
        3'b000: TakeBranchE = Zero;
        3'b001: TakeBranchE = !Zero;
        3'b100: TakeBranchE = ALUR31;
        3'b101: TakeBranchE = !ALUR31;
        3'b110: TakeBranchE = ALUR31;
        3'b111: TakeBranchE = !ALUR31;
        default: TakeBranchE = 0;
    endcase
end

assign PCSrcE = ((TakeBranchE & BranchE) | JumpE | jalrE) ? 2'b01 : 2'b00;

MW_PL_REG MW(
    .clk        (clk),
    .reset      (reset),
    .FlushMW    (1'b0),
    .StallMW    (1'b0),
    .FT_StallMW (1'b0),
    .FT_FlushMW (FT_FlushMW),
    .PCE        (PCE),
    .RegWriteE  (RegWriteE),
    .ResultSrcE (ResultSrcE),
    .MemWriteE  (MemWriteE),
    .ALUResult  (ALUResult),
    .LauiPC     (LauiPC),
    .RD2E       (RD2E),
    .InstrE     (InstrE),
    .RdE        (RdE),
    .PC4E       (PC4E),
    .PCMW       (PCMW),
    .RegWriteMW (RegWriteMW),
    .ResultSrcMW(ResultSrcMW),
    .MemWriteMW (MemWriteMW),
    .ALUResultMW(ALUResultMW),
    .LauiPCMW   (LauiPCMW),
    .RD2MW      (RD2MW),
    .InstrMW    (InstrMW),
    .RdMW       (RdMW),
    .PC4MW      (PC4MW)
);

assign Mem_WrData = RD2MW;
assign Mem_WrAddr = ALUResultMW;

WB_PL_REG WB(
    .clk        (clk),
    .reset      (reset),
    .StallWB    (1'b0),
    .FT_StallWB (1'b0),
    .PCMW       (PCMW),
    .RegWriteMW (RegWriteMW),
    .ResultSrcMW(ResultSrcMW),
    .ALUResultMW(ALUResultMW),
    .LauiPCMW   (LauiPCMW),
    .ReadData   (ReadData),
    .RdMW       (RdMW),
    .PC4MW      (PC4MW),
    .PCWB       (PCWB),
    .RegWriteWB (RegWriteWB),
    .ResultSrcWB(ResultSrcWB),
    .ALUResultWB(ALUResultWB),
    .LauiPCWB   (LauiPCWB),
    .ReadDataWB (ReadDataWB),
    .RdWB       (RdWB),
    .PC4WB      (PC4WB)
);

mux4 #(32) resultmux(ALUResultWB, ReadDataWB, PC4WB, LauiPCWB, ResultSrcWB, Result);

HAZARD_UNIT HU(
    RS1D, RS2D, RS1E, RS2E, RdD, RdE, RdMW, RdWB,
    RegWriteMW, RegWriteWB, ResultSrcE,
    PCSrcE, Branch, Jump, Jalr, BranchE, TakeBranchE, jalrE,
    PC4D, clk, PCRecall,
    ForwardAE, ForwardBE,
    StallPC, StallF, StallD, FlushF, FlushD, PCControl
);

fault_tolerance_unit ft_unit(
    .pc4_addr_err_flag     (pc4_addr_err_flag),
    .imem_S_err_flag       (imem_S_err_flag),
    .imem_D_err_flag       (imem_D_err_flag),
    .dmem_S_err_flag       (dmem_S_err_flag),
    .dmem_D_err_flag       (dmem_D_err_flag),
    .rf_S_err_flag         (rf_S_err_flag),
    .rf_D_err_flag         (rf_D_err_flag),
    .alu_err_flag          (err_flag_alu),
    .auipc_addr_err_flag   (auipc_err_flag),
    .alu_sig               (alu_sig_to_ft),
    .PCE                   (PCE),
    .InstrE                (InstrE),
    .PCControl             (PCControl),
    .instrD                (InstrD),
    .PCD                   (PCD),
    .sig_control           (sig_control),
    .decode_stage_sig      (decode_stage_sig),
    .FT_StallPC            (FT_StallPC),
    .FT_FlushPC            (FT_FlushPC),
    .FT_StallF             (FT_StallF),
    .FT_FlushF             (FT_FlushF),
    .FT_StallD             (FT_StallD),
    .FT_FlushD             (FT_FlushD),
    .FT_FlushMW            (FT_FlushMW),
    .FT_PCControl          (FT_PCControl),
    .PC_FT_Recall          (PC_FT_Recall),
    .decode_stage_upset_o  (decode_stage_upset),
    .execute_valid_o       (ft_execute_valid),
    .execute_stage_upset_o (ft_execute_stage_upset),
    .exec_sig_mismatch_o   (exec_sig_mismatch_dbg)
);

endmodule
