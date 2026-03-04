module alu #(parameter WIDTH = 32) (
    input       [WIDTH-1:0] a, b,
    input       [3:0]       alu_ctrl,
    output reg  [WIDTH-1:0] alu_out,
    output                  zero,
    output                  err_flag_alu,
    output reg  [3:0]       alu_sig
);

    reg signed [WIDTH-1:0] a_signed, b_signed;
    reg [WIDTH-1:0] alu_temp;

    wire [WIDTH:0] add_ext     = {1'b0, a} + {1'b0, b};
    wire [WIDTH-1:0] add_res   = add_ext[WIDTH-1:0];
    wire             add_carry = add_ext[WIDTH];

    wire [WIDTH:0]   sub_ext    = {1'b0, a} + {1'b0, ~b} + {{WIDTH{1'b0}}, 1'b1};
    wire [WIDTH-1:0] sub_res    = sub_ext[WIDTH-1:0];
    wire             carry_out  = sub_ext[WIDTH];  // 1 => no borrow, 0 => borrow

    wire sgn_a   = a[WIDTH-1];
    wire sgn_b   = b[WIDTH-1];
    wire sgn_res = sub_res[WIDTH-1];

    wire ov_sub        = (sgn_a ^ sgn_b) & (sgn_a ^ sgn_res);
    wire slt_expected  = sgn_res ^ ov_sub;
    wire sltu_expected = ~carry_out;

    reg  [4:0] r_a, r_b;
    reg  [4:0] r_pred;
    reg  [4:0] r_full;
    reg        check_enable;

    reg  [6:0] sum_add;
    reg  [6:0] sum_sub;

    reg        slt_err;
    reg        sltu_err;
    reg        and_err;
    reg        or_err;
    reg        xor_err;

    function [4:0] residue31;
        input [WIDTH-1:0] x;
        begin
            residue31 = x % 31;
        end
    endfunction

    always @* begin
        a_signed     = a;
        b_signed     = b;
        alu_temp     = {WIDTH{1'b0}};
        alu_sig      = 4'b0000;

        r_a          = 5'd0;
        r_b          = 5'd0;
        r_pred       = 5'd0;
        r_full       = 5'd0;
        check_enable = 1'b0;

        sum_add      = 7'd0;
        sum_sub      = 7'd0;

        slt_err      = 1'b0;
        sltu_err     = 1'b0;
        and_err      = 1'b0;
        or_err       = 1'b0;
        xor_err      = 1'b0;

        case (alu_ctrl)
            4'b0000: begin
                alu_sig      = alu_ctrl;
                alu_temp     = add_res;
                check_enable = 1'b1;

                r_a = residue31(a);
                r_b = residue31(b);

                // 2^32 mod 31 = 4. If carry wraps, subtract 4 (== add 27 mod 31).
                sum_add = {2'b00, r_a} + {2'b00, r_b} + (add_carry ? 7'd27 : 7'd0);
                r_pred  = sum_add % 31;
            end

            4'b0001: begin
                alu_sig      = alu_ctrl;
                alu_temp     = sub_res;
                check_enable = 1'b1;

                r_a = residue31(a);
                r_b = residue31(b);

                // If borrow happened (carry_out=0), wrapped result added 2^32 => add 4 to residue.
                sum_sub = {2'b00, r_a} + {2'b00, (5'd31 - r_b)} + (!carry_out ? 7'd4 : 7'd0);
                r_pred  = sum_sub % 31;
            end

            4'b0010: begin
                alu_sig  = alu_ctrl;
                alu_temp = a & b;
                if ( ( (alu_temp & ~a) != {WIDTH{1'b0}} ) ||
                     ( (alu_temp & ~b) != {WIDTH{1'b0}} ) )
                    and_err = 1'b1;
            end

            4'b0011: begin
                alu_sig  = alu_ctrl;
                alu_temp = a | b;
                if ( ((a | b) & ~alu_temp) != {WIDTH{1'b0}} )
                    or_err = 1'b1;
            end

            4'b0100: begin
                alu_sig  = alu_ctrl;
                alu_temp = a ^ b;
                if ( (^alu_temp) != ((^a) ^ (^b)) )
                    xor_err = 1'b1;
            end

            4'b0101: begin
                alu_sig  = alu_ctrl;
                alu_temp = (a_signed < b_signed) ? {{WIDTH-1{1'b0}}, 1'b1}
                                                 : {WIDTH{1'b0}};
                if (alu_temp[0] != slt_expected)
                    slt_err = 1'b1;
            end

            4'b0110: begin
                alu_sig  = alu_ctrl;
                alu_temp = a >> b[4:0];
            end

            4'b0111: begin
                alu_sig  = alu_ctrl;
                alu_temp = a << b[4:0];
            end

            4'b1000: begin
                alu_sig  = alu_ctrl;
                alu_temp = a_signed >>> b[4:0];
            end

            4'b1001: begin
                alu_sig  = alu_ctrl;
                alu_temp = (a < b) ? {{WIDTH-1{1'b0}}, 1'b1}
                                   : {WIDTH{1'b0}};
                if (alu_temp[0] != sltu_expected)
                    sltu_err = 1'b1;
            end

            default: begin
                alu_sig  = 4'b0000;
                alu_temp = {WIDTH{1'b0}};
            end
        endcase

        r_full  = residue31(alu_temp);
        alu_out = alu_temp;
    end

    assign zero = (alu_out == {WIDTH{1'b0}});

    wire residue_err = check_enable && (r_pred != r_full);

    assign err_flag_alu = residue_err | slt_err | sltu_err | and_err | or_err | xor_err;

endmodule
