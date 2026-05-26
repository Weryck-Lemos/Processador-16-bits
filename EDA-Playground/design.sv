//FSM
`timescale 1ns / 1ps

module FSM #(parameter N=16)(
    input                clk,
    input                rst,
    output reg           ROM_en,
    output reg           PC_clr,
    output reg           PC_inc,
    output reg           IR_load,
    input      [N-1:0]   IR_data,
    output reg [N-1:0]   Immed,
    output reg           RAM_sel,
    output reg           RAM_we,
    output reg [1:0]     RF_sel,
    output reg [2:0]     Rd_sel,
    output reg           Rd_wr,
    output reg [2:0]     Rm_sel,
    output reg [2:0]     Rn_sel,
    output reg [3:0]     ula_op,
    input Z,
    input C,
    output reg PC_ld,
    input [N-1:0] PC_value,
    output reg [N-1:0] PC_data,
    
    //novo** PILHA
    output reg           SP_inc,
    output reg           SP_dec,
    output reg           RAM_addr_sel,

    //*novo E/S
    output reg           IO_rd,
    output reg           IO_wr
);

    // definição dos estados
    localparam  init           = 4'd0,
                fetch          = 4'd1,
                decode         = 4'd2,
                exec_halt      = 4'd3, 
                exec_mov       = 4'd4,
                exec_load      = 4'd5,
                exec_store     = 4'd6,
                exec_ula       = 4'd7,
                exec_nop       = 4'd8,
                exec_desvio    = 4'd9,
                exec_es        = 4'd10,
                exec_pilha     = 4'd11,
                exec_pop_read  = 4'd12; //NOVO ESTADO CORRECAO DO POP
            
    reg [3:0] ps, ns;

    always @(posedge clk or posedge rst) begin
        if(rst) ps <= init;
        else    ps <= ns;
    end

    // Lógica de próximo estado
    always @(*) begin
        case(ps)
            init:   ns = fetch;
            fetch:  ns = decode;
            
            decode: begin
                if(IR_data == 16'h0000)      ns = exec_nop;
                else if(IR_data == 16'hFFFF) ns = exec_halt;
                else begin
                    case(IR_data[15:12])
                        4'b0000: begin
                            if (IR_data[11] == 1'b0) begin
                                case(IR_data[1:0])
                                    2'b01: ns = exec_pilha; // PUSH
                                    2'b10: ns = exec_pilha; // POP (Inicia em exec_pilha)
                                    2'b11: ns = exec_ula;   // CMP
                                    default: ns = exec_nop;
                                endcase
                            end
                            else if (IR_data[11] == 1'b1) begin
                                ns = exec_desvio;    // desvio
                            end
                            else ns = exec_nop;
                        end
                        4'b0001: ns = exec_mov;
                        4'b0010: ns = exec_store;
                        4'b0011: ns = exec_load;
                        4'b0100, 4'b0101, 4'b0110, 
                        4'b0111, 4'b1000, 4'b1001, 4'b1010, 
                        4'b1011, 4'b1100, 4'b1101, 4'b1110: ns = exec_ula;
                        4'b1111: ns = exec_es;
                        default: ns = exec_nop;
                    endcase
                end
            end
            
            exec_halt:  ns = exec_halt;
            
            // Tratamento do estado de pilha para decidir o próximo passo
            exec_pilha: begin
                if(IR_data[0]) ns = fetch;         // PUSH termina direto e vai para o fetch
                else           ns = exec_pop_read; // POP precisa de mais um ciclo para ler a RAM
            end
            
            exec_pop_read: ns = fetch;             // Fim do ciclo de POP, retorna ao fetch
            
            exec_nop, exec_mov, exec_load, exec_store, exec_ula, exec_desvio, exec_es: ns = fetch;
            default: ns = init;
        endcase
    end

    // Lógica de saída/sinais de controle
    always @(*) begin
        // Evitar latch
        PC_clr  = 0; PC_inc  = 0; ROM_en  = 0; IR_load = 0;
        Immed   = 16'h0000; RAM_sel = 0; RAM_we  = 0;
        RF_sel  = 2'b00; Rd_sel  = 3'b000; Rd_wr   = 0;
        Rm_sel  = 3'b000; Rn_sel  = 3'b000; ula_op = 4'b0000;
        PC_ld = 0; PC_data = 16'h0000;

        //novo** pilha e E/S
        SP_inc = 0; SP_dec = 0; RAM_addr_sel = 0;
        IO_rd = 0; IO_wr = 0;
        
        case(ps)
            init: begin
                PC_clr = 1;
            end
            
            fetch: begin
                PC_inc  = 1;
                ROM_en  = 1;
                IR_load = 1;
            end

            exec_mov: begin
                Immed   = {8'h00, IR_data[7:0]};
                Rm_sel  = IR_data[7:5];
                Rd_sel  = IR_data[10:8];
                RF_sel  = {IR_data[11], 1'b0};  // 10=imediato, 00=reg
                Rd_wr   = 1;
            end

            exec_load: begin
                Rd_sel  = IR_data[10:8];
                RF_sel  = 2'b01;  // RAM
                Rd_wr   = 1;
            end

            exec_store: begin
                Immed   = {8'h00, IR_data[10:8], IR_data[4:0]};
                Rm_sel  = IR_data[10:8];  // Dado
                Rn_sel  = IR_data[2:0];   // Endereço
                RAM_sel = IR_data[11];
                RAM_we  = 1;
            end

            exec_ula: begin
                Rd_sel  = IR_data[11:9];
                Rm_sel  = IR_data[8:6];
                Rn_sel  = IR_data[5:3];
                ula_op  = IR_data[15:12];
                RF_sel  = 2'b11;  // ULA
                Rd_wr   = 1;
                
                // CMP não escreve resultado
                if(IR_data[15:12] == 4'b0000) begin
                    Rd_wr = 0;
                    Rm_sel = IR_data[7:5];
                    Rn_sel = IR_data[4:2];
                end
            end

            exec_desvio: begin
                Immed = {{7{IR_data[10]}}, IR_data[10:2]};
                case(IR_data[1:0])
                    //jump sem condição
                    2'b00:begin
                        PC_ld = 1;
                        PC_data = PC_value + Immed;
                    end
                    2'b01:begin
                        if(Z && !C) begin
                            PC_ld   = 1;
                            PC_data = PC_value + Immed;
                        end
                    end
                    2'b10:begin
                        if(!Z && C) begin
                            PC_ld   = 1;
                            PC_data = PC_value + Immed;
                        end
                    end
                    2'b11:begin
                        if(!Z && !C) begin
                            PC_ld   = 1;
                            PC_data = PC_value + Immed;
                        end
                    end
                endcase
            end

            exec_es:begin
                if(!IR_data[11] && IR_data[1:0] == 2'b10)begin
                    Rm_sel = IR_data[10:8];
                    IO_wr = 1;
                end
                else if(IR_data[11] && IR_data[7:5] == 3'b000)begin
                    Immed = {8'h00, IR_data[7:0]};
                    IO_wr = 1;
                end
                else if(IR_data[1:0] == 2'b01)begin
                    Rd_sel = IR_data[10:8];
                    RF_sel = 2'b01;
                    Rd_wr = 1;
                    IO_rd = 1;
                end
            end

            exec_pilha:begin
                if(IR_data[0]) begin // PUSH
                    SP_dec       = 1;
                    Rn_sel       = IR_data[10:8]; 
                    RAM_sel      = 0;  
                    RAM_addr_sel = 1;          
                    RAM_we       = 1;        
                end
                else begin           // POP (Parte 1: Atualiza ponteiro)
                    SP_inc       = 1;  // Incrementa para apontar ao dado armazenado
                end
            end

            exec_pop_read: begin     // POP (Parte 2: Efetua a leitura física da RAM)
                RAM_addr_sel = 1;           
                Rd_sel       = IR_data[10:8];
                RF_sel       = 2'b01; // Mux seleciona dado vindo da RAM        
                Rd_wr        = 1;     // Habilita escrita no banco de registradores   
            end

            exec_halt: begin
                // Mantém tudo parado
            end
        endcase
    end

endmodule

//control_unit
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


//datapath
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


//ula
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


//register_file
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.03.2026 11:42:41
// Design Name: 
// Module Name: register_file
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

module register_file #(parameter N=16)(
    input clk, rst, Rd_wr,
    input [2:0] Rd_sel, Rm_sel, Rn_sel,
    input [N-1:0] Rd,
    output [N-1:0] Rm, Rn 
);

    reg [N-1:0] registers [0:7];
    integer i;
    
    always @(posedge clk) begin
        if(rst) begin
            for(i = 0; i < 8; i = i + 1) begin
                registers[i] <= {N{1'b0}};
            end
        end else if(Rd_wr) begin
            registers[Rd_sel] <= Rd;
        end
    end
    
    assign Rm = registers[Rm_sel];
    assign Rn = registers[Rn_sel];
endmodule


//mux_2x1
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 22.03.2026 14:30:20
// Design Name: 
// Module Name: mux_2x1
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


module mux_2x1 #(parameter N=16)(
    input [N-1:0] I0, I1,
    input sel,
    output [N-1:0] O0
);

assign O0 = sel ? I1 : I0;

endmodule


//mux_4x1
`timescale 1ns / 1ps

module mux_4x1 #(parameter N=16)(
    input  [N-1:0] I0,I1,I2,I3,
    input  [1:0] sel,
    output reg [N-1:0] O0
);

always @(*)begin
    case(sel)
        2'b00: O0=I0;
        2'b01: O0=I1;
        2'b10: O0=I2;
        2'b11: O0=I3;
        default: O0<= {N{1'b0}};
    endcase
end
   
endmodule

//registrador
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
