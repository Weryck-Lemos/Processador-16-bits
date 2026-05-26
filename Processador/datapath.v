`timescale 1ns / 1ps

module datapath #(parameter N = 16) (
    input clk,
    input rst,
    input Rd_wr,
    input [2:0] Rd_sel,
    input [2:0] Rm_sel,
    input [2:0] Rn_sel,
    input [3:0] ula_op,
    input  [N-1:0] ram_din,
    output [N-1:0] ram_dout,
    output [N-1:0] ram_addr,
    input [N-1:0] immediate,
    input [1:0] RF_source,
    input RAM_sel,
    output Z,
	output C,

    //*novo
    input RAM_addr_sel,
    input [N-1:0] SP_in
);

    wire [N-1:0] s_RF_din;
    wire [N-1:0] s_Rm_dout;
    wire [N-1:0] s_Rn_dout;
    wire [N-1:0] s_ula_Q_to_RF_source;
    wire [N-1:0] s_mem_dout_to_RF_source;
    

    ula #(.N(N)) DUT_ULA (
        .A(s_Rm_dout),
        .B(s_Rn_dout),
        .Q(s_ula_Q_to_RF_source),
        .op(ula_op),
        .Z(Z),
        .C(C)
    );

    register_file #(.N(N)) DUT_RF (
        .clk(clk),
        .rst(rst),
        .Rd_wr(Rd_wr),
        .Rd_sel(Rd_sel),
        .Rm_sel(Rm_sel),
        .Rn_sel(Rn_sel),
        .Rd(s_RF_din),
        .Rm(s_Rm_dout),
        .Rn(s_Rn_dout)
    );

    mux_2x1 #(.N(N)) DUT_mux_2x1 (
        .I0(s_Rn_dout),
        .I1(immediate),
        .sel(RAM_sel),
        .O0(ram_dout)
    );

    mux_4x1 #(.N(N)) DUT_mux_4x1 (
        .I0(s_Rn_dout),
        .I1(s_mem_dout_to_RF_source),
	    .I2(immediate),
	    .I3(s_ula_Q_to_RF_source),
        .sel(RF_source),
        .O0(s_RF_din)
    );

    assign s_mem_dout_to_RF_source = ram_din;

    //mux do endereço de RAM
    assign ram_addr = RAM_addr_sel ? SP_in : s_Rm_dout;

endmodule
