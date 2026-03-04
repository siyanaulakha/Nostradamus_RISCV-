module FT_IO_RISCV (
    input         clk, reset,
    input         Ext_MemWrite,
    input  [31:0] Ext_WriteData, Ext_DataAdr,
    output        MemWrite,
    output [31:0] WriteData, DataAdr, ReadData,
    output [31:0] PC, Result
);

wire [31:0] Instr,InstrMW;
wire [31:0] DataAdr_rv32, WriteData_rv32;
wire        MemWrite_rv32;
wire        imem_S_err_flag,imem_D_err_flag;
wire        dmem_S_err_flag,dmem_D_err_flag;

riscv_cpu rvcpu    (clk, reset, PC, Instr,
                    MemWrite_rv32, DataAdr_rv32,
                    WriteData_rv32, ReadData,InstrMW, Result, imem_S_err_flag,imem_D_err_flag,dmem_S_err_flag,dmem_D_err_flag);
instr_mem instrmem (PC, Instr,imem_S_err_flag,imem_D_err_flag);
data_mem  datamem  (clk, MemWrite, InstrMW[14:12], DataAdr, WriteData, ReadData,dmem_S_err_flag,dmem_D_err_flag);

assign MemWrite  = (Ext_MemWrite && reset) ? 1 : MemWrite_rv32;
assign WriteData = (Ext_MemWrite && reset) ? Ext_WriteData : WriteData_rv32;
assign DataAdr   = reset ? Ext_DataAdr : DataAdr_rv32;

endmodule

