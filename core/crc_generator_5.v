module crc_generator_5 (
    input  [15:0] regfile_sig,
    input  [1:0]  imm_sig,
    output [4:0]  s_bit
);

    wire [17:0] msg;
    assign msg = {regfile_sig, imm_sig};

    localparam [4:0] INIT = 5'b11111;
    localparam [4:0] POLY = 5'b10101;

    reg [4:0] c;
    reg fb;
    integer i;

    always @(*) begin
        c = INIT;
        for (i = 17; i >= 0; i = i - 1) begin
            fb = c[4] ^ msg[i];
            c  = {c[3:0], 1'b0};
            if (fb)
                c = c ^ POLY;
        end
    end

    assign s_bit = c;

endmodule
