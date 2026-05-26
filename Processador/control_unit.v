`timescale 1ns / 1ps

module control_unit #(parameter N = 16) (
    input clk,
    input reset,
    output ROM_en,
    output [N-1:0] ROM_addr,
    input  [N-1:0] IR_data,
    output [N-1:0] Immed,
    output RAM_sel,
    output RAM_we,
    output [1:0] RF_sel,
    output [2:0] Rd_sel,
    output Rd_wr,
    output [2:0] Rm_sel,
    output [2:0] Rn_sel,
    output [3:0] Ula_Op,
    output [N-1:0] dbg_ir,
    output [3:0] dbg_state,

    //*novo 
    output RAM_addr_sel,
    output [N-1:0] SP_out,

    //*novo E/S
    output IO_rd,
    output IO_wr,
    
    //*novo flags
    input ula_Z,
    input ula_C
);

    wire s_pc_clr;
    wire [N-1:0] s_pc_din;
    wire [N-1:0] s_pc_dout;
    wire s_pc_inc;
    wire s_ir_ld;
    wire [N-1:0] s_ir_dout;

    //*novo fios
    wire s_pc_ld;
    wire [N-1:0] s_pc_jmp;
    wire s_sp_inc;
    wire s_sp_dec; 
    reg Z_reg;
    reg C_reg;

    FSM #(.N(N)) controlador (
        .clk(clk),
        .rst(reset),
        .PC_clr(s_pc_clr),
        .PC_inc(s_pc_inc),
        .ROM_en(ROM_en),
        .IR_load(s_ir_ld),
        .IR_data(s_ir_dout),
        .Immed(Immed),
        .RAM_sel(RAM_sel),
        .RAM_we(RAM_we),
        .RF_sel(RF_sel),
        .Rd_sel(Rd_sel),
        .Rd_wr(Rd_wr),
        .Rm_sel(Rm_sel),
        .Rn_sel(Rn_sel),
        .ula_op(Ula_Op),
        .Z(Z_reg),
        .C(C_reg),
        .PC_ld(s_pc_ld),
        .PC_data(s_pc_jmp),
        .PC_value(s_pc_dout),

    //Novo
        .SP_inc(s_sp_inc),
        .SP_dec(s_sp_dec),
        .RAM_addr_sel(RAM_addr_sel),

    //*Novo
        .IO_rd(IO_rd),
        .IO_wr(IO_wr)  
    );


    registrador #(.N(N)) IR (
        .clk(clk),
        .rst(reset),
        .ld(s_ir_ld),
        .d(IR_data),
        .q(s_ir_dout)
    );
    
    registrador #(.N(N)) PC (
        .clk(clk),
        .rst(s_pc_clr),
        .ld(s_pc_inc | s_pc_ld),
        .d(s_pc_ld ? s_pc_jmp: s_pc_din),
        .q(s_pc_dout)
    );

    //*novo hardware do stack pointer
    reg [N-1:0] sp_reg;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            sp_reg <= 16'd255;
        end else if (s_sp_inc) begin
            sp_reg <= sp_reg + 1;
        end else if (s_sp_dec) begin
            sp_reg <= sp_reg - 1;
        end
    end

    assign SP_out = sp_reg;


    //*novo hardware de flags Z e C
    wire flags_we = (RF_sel == 2'b11);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            Z_reg <= 1'b0;
            C_reg <= 1'b0;
        end else if (flags_we) begin
            Z_reg <= ula_Z;
            C_reg <= ula_C;
        end
    end



    assign s_pc_din = s_pc_dout + 1;
    assign ROM_addr = s_pc_dout;
    assign dbg_ir = s_ir_dout;
    assign dbg_state = controlador.ps;

endmodule
