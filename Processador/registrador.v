`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.03.2026 08:56:52
// Design Name: 
// Module Name: registrador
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


module registrador #(parameter N = 16)(
    input clk, rst, ld,
    input  [N-1:0] d,
    output reg [N-1:0] q
);

always @(posedge clk) begin
    if(rst) q <= {N{1'b0}};
    else if(ld) q <= d;
end

endmodule
