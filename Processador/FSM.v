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
                else begin           // atualiza ponteiro
                    SP_inc       = 1;  // Incrementa para apontar ao dado armazenado
                end
            end

            exec_pop_read: begin     // Efetua a leitura física da RAM)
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