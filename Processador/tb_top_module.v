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
