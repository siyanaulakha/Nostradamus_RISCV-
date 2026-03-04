// adder.v - logic for adder

module adder #(parameter WIDTH = 32) (
    input       [WIDTH-1:0] a, b,
    output   reg   [WIDTH-1:0] sumf,
    output reg err_flag_addr
);

(* keep = "true" *) wire [WIDTH-1:0] sum1, sum2, sum3;

(* dont_touch = "true" *) adder_prim #(WIDTH) adder1 (.a(a), .b(b), .sum(sum1));
(* dont_touch = "true" *) adder_prim #(WIDTH) adder2 (.a(a), .b(b), .sum(sum2));
(* dont_touch = "true" *) adder_prim #(WIDTH) adder3 (.a(a), .b(b), .sum(sum3));

always @(*) begin

err_flag_addr = 1'b0;
sumf          = {WIDTH{1'b0}};

if ((sum1 == sum2) && (sum2 == sum3)) begin
    sumf = sum1;
    end else if (sum1 == sum2)begin
    sumf = sum1;
    end else if (sum1 == sum3)begin
    sumf = sum1;
    end else if (sum2 == sum3)begin
    sumf = sum2;
    end else begin
    err_flag_addr = 1'b1;
    end

end


endmodule


module adder_prim #(parameter WIDTH = 32) (
    input  [WIDTH-1:0] a, b,
    output [WIDTH-1:0] sum
);

assign sum = a + b;

endmodule
