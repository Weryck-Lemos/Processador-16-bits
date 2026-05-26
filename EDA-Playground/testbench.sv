//top_module
`timescale 1ns / 1ps

module top_module #(parameter N = 16) (
    input  clk,
    input  reset,
    input [N-1:0] in_port,
    output reg [N-1:0] out_port
);
    //ROM
    wire         ROM_en;
    wire [N-1:0] ROM_addr;
    wire [N-1:0] IR_data;
    
    //RAM
    wire RAM_sel;
    wire RAM_we;
    wire RAM_addr_sel;
    wire [N-1:0] ram_addr;
    wire [N-1:0] ram_dout;
    wire [N-1:0] ram_read_data;
    wire [N-1:0] datapath_din;

    //Datapath
    wire [1:0]   RF_sel;
    wire [2:0]   Rd_sel;
    wire [2:0]   Rm_sel;
    wire [2:0]   Rn_sel;
    wire         Rd_wr;
    wire [3:0]   ula_op;
    wire [N-1:0] Immed;
    wire [N-1:0] SP_wire;
    wire         ula_Z;
    wire         ula_C;

    // E/S
    wire         IO_rd;
    wire         IO_wr;
    wire [N-1:0] dbg_ir;
    wire [3:0]   dbg_state;


    // se IO_rd = 1 ignora a RAM e lê  in_port
    assign datapath_din = IO_rd ? in_port : ram_read_data;

    //se IO_wr = 1 joga o valor no out_port
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            out_port <= 16'd0;
        end 
        else if (IO_wr) begin
            if (dbg_ir[11] == 1'b1) 
                out_port <= Immed;
            else 
                out_port <= ram_addr; 
        end
    end

    
    control_unit #(.N(N)) CU (
        .clk          (clk),
        .reset        (reset),
        .ROM_en       (ROM_en),
        .ROM_addr     (ROM_addr),
        .IR_data      (IR_data),
        .Immed        (Immed),
        .RAM_sel      (RAM_sel),
        .RAM_we       (RAM_we),
        .RF_sel       (RF_sel),
        .Rd_sel       (Rd_sel),
        .Rd_wr        (Rd_wr),
        .Rm_sel       (Rm_sel),
        .Rn_sel       (Rn_sel),
        .Ula_Op       (ula_op),
        .dbg_ir       (dbg_ir),
        .dbg_state    (dbg_state),
        .RAM_addr_sel (RAM_addr_sel),
        .SP_out       (SP_wire),
        .IO_rd        (IO_rd),
        .IO_wr        (IO_wr),
        .ula_Z        (ula_Z),
        .ula_C        (ula_C)
    );

    datapath #(.N(N)) DP (
        .clk          (clk),
        .rst          (reset),
        .Rd_wr        (Rd_wr),
        .Rd_sel       (Rd_sel),
        .Rm_sel       (Rm_sel),
        .Rn_sel       (Rn_sel),
        .ula_op       (ula_op),
        .ram_din      (datapath_din),
        .ram_dout     (ram_dout),
        .ram_addr     (ram_addr),
        .immediate    (Immed),
        .RF_source    (RF_sel),
        .RAM_sel      (RAM_sel),
        .Z            (ula_Z),
        .C            (ula_C),
        .RAM_addr_sel (RAM_addr_sel),
        .SP_in        (SP_wire)
    );

    
    // ROM
    reg [N-1:0] mem_rom [0:255];
    initial begin
        $readmemh("programa.txt", mem_rom); 
    end
    assign IR_data = (ROM_en) ? mem_rom[ROM_addr[7:0]] : 16'h0000;

    // RAM
    reg [N-1:0] mem_ram [0:255];
    always @(posedge clk) begin
        if (RAM_we) begin
            mem_ram[ram_addr[7:0]] <= ram_dout;
        end
    end
    assign ram_read_data = mem_ram[ram_addr[7:0]];

endmodule


// tb_top_module
`timescale 1ns / 1ps

module tb_top_module();

    reg         clk;
    reg         reset;
    reg  [15:0] in_port;
    wire [15:0] out_port;

    top_module #(.N(16)) dut (
        .clk      (clk),
        .reset    (reset),
        .in_port  (in_port),
        .out_port (out_port)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("tb_top_module.vcd");
        $dumpvars(0, tb_top_module);
    end

    //Sequência de teste
    initial begin
        // Inicialização
        clk   = 0;
        reset = 1;
        in_port = 16'h0000;

        //Reset
        repeat(2) @(posedge clk);
        reset = 0;

        //Valores de exemplo para entrada (caso haja instrução IN)
        @(posedge clk);
        in_port = 16'h1234;
        @(posedge clk);
        in_port = 16'h5678;

        //Até o estado HALT ou tempo limite de 5000 ns (500 ciclos)
        repeat(500) @(posedge clk);
        
        $display("Simulação finalizada.");
        $finish;
    end

    //Grandessíssimo monitoramento
    always @(posedge clk) begin
        $display("Tempo = %0t ns, PC = %h, IR = %h, Estado = %d, out_port = %h",
                 $time, dut.CU.ROM_addr, dut.dbg_ir, dut.dbg_state, out_port);
    end

    //Para no HALT
    initial begin
        wait(dut.dbg_state == 4'd3);   // estado exec_halt
        $display("Instrução HALT executada. Parando simulação.");
        #100;
        $finish;
    end

endmodule
