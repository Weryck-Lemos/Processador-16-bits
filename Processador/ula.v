`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.03.2026 21:41:09
// Design Name: 
// Module Name: ula
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module ula #(parameter N=16)(
    input [N-1:0] A, B,
    input [3:0] op,
    output reg [N-1:0] Q,
    output reg Z, C
);

wire   [2*N-1:0] s_mul;
assign s_mul = A*B;

always@(*)begin
    Z = 1'b0;
    C = 1'b0;


    case (op)
        4'b0000: begin
            Q = A-B;
            Z = (A == B) ? 1'b1 : 1'b0;
            C = (A < B) ? 1'b1 : 1'b0;
        end
        4'b0100: Q = A + B;
        4'b0101: Q = A - B;
        4'b0110:  Q = s_mul[N-1:0];
        4'b0111: Q = A & B;
        4'b1000: Q = A | B;
        4'b1001: Q = ~A;
        4'b1010: Q = A ^ B;
        4'b1011: Q = A >> B;
        4'b1100: Q = A << B;
        4'b1101: Q = {A[0], A[N-1:1]};
        4'b1110: Q = {A[N-2:0], A[N-1]};
        default: Q = Q;
    endcase
end

endmodule
