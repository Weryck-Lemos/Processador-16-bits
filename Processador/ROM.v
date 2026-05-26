`timescale 1ns / 1ps

module ROM (
    input  [15:0] addr,
    input         en,
    input         clk,
    output reg [15:0] dout
);
    reg [7:0] ROM_DATA [0:127];

    initial begin
        ROM_DATA[0] = 8'h19; ROM_DATA[1] = 8'h07; // mov r1, r7
        ROM_DATA[2] = 8'h1A; ROM_DATA[3] = 8'h05; // mov r2, r5
        ROM_DATA[4] = 8'h43; ROM_DATA[5] = 8'h28; // add r1, r2 -> r3
        ROM_DATA[6] = 8'hF0; ROM_DATA[7] = 8'h62; // out r3
        ROM_DATA[8] = 8'h00; ROM_DATA[9] = 8'h05; // push r1
        ROM_DATA[10]= 8'h00; ROM_DATA[11]= 8'h09; // push r2
        ROM_DATA[12]= 8'h00; ROM_DATA[13]= 8'h0D; // push r3
        ROM_DATA[14]= 8'hF4; ROM_DATA[15]= 8'h01; // in r4
        ROM_DATA[16]= 8'h00; ROM_DATA[17]= 8'h2B; // cmp r1, r2
        ROM_DATA[18]= 8'h01; ROM_DATA[19]= 8'h02; // pop r1
        ROM_DATA[20]= 8'h02; ROM_DATA[21]= 8'h02; // pop r2
        ROM_DATA[22]= 8'h03; ROM_DATA[23]= 8'h02; // pop r3
        
        for (integer i = 24; i < 128; i = i + 1) begin
            ROM_DATA[i] = 8'h00;
        end
    end

    always @(posedge clk) begin
        if (en) begin
            //: dout[7:0] recebe addr+1 e dout[15:8] recebe addr
            dout[7:0]  <= ROM_DATA[addr + 1];
            dout[15:8] <= ROM_DATA[addr];
        end
    end

endmodule
