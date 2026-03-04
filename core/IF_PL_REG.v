module IF_PL_REG #(parameter WIDTH = 32)(
    input clk, reset,
    input [WIDTH-1:0] Instr,
    input [WIDTH-1:0] PC_in,
    input [WIDTH-1:0] PC4_in,
    input Stall, Flush,
    input FT_StallF, FT_FlushF,
    output reg [WIDTH-1:0] InstrF,
    output reg [WIDTH-1:0] PCF,
    output reg [WIDTH-1:0] PC4_out
);
    wire stall_eff;
    wire flush_eff;

    assign stall_eff = Stall | FT_StallF;
    assign flush_eff = Flush | FT_FlushF;

    always @(posedge clk or posedge reset) begin
        if (reset || flush_eff) begin
            InstrF  <= 0;
            PCF     <= 0;
            PC4_out <= 0;
        end else if (!stall_eff) begin
            InstrF  <= Instr;
            PCF     <= PC_in;
            PC4_out <= PC4_in;
        end
    end
endmodule
