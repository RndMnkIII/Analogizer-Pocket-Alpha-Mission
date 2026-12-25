// Scan codes in, player words out.
`timescale 1ns/1ps
module tb;
    reg clk = 0;
    always #10 clk = ~clk;
    reg ena = 1, code_new = 1;
    reg [7:0] code = 0;
    wire [15:0] p1, p2;
    am_keyboard dut (.*);
    integer errors = 0;

    task send(input [7:0] c);
        @(negedge clk) code_new = 0;
        repeat (3) @(negedge clk);
        code = c; code_new = 1;
        repeat (3) @(negedge clk);
    endtask
    task expect_(input [15:0] w1, input [15:0] w2);
        repeat (2) @(negedge clk);
        if (p1 !== w1 || p2 !== w2) begin errors++; $display("got %h %h want %h %h", p1, p2, w1, w2); end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        send(8'hE0); send(8'h75);             expect_(16'h0001, 16'h0000);   // up
        send(8'h14); send(8'h1C);             expect_(16'h0011, 16'h0010);   // + L Ctrl, A
        send(8'h75);                          expect_(16'h0011, 16'h0010);   // keypad 8 is not up
        send(8'hE0); send(8'hF0); send(8'h75); expect_(16'h0010, 16'h0010);  // up released
        send(8'hF0); send(8'h14); send(8'hF0); send(8'h1C); expect_(16'h0000, 16'h0000);
        send(8'h16); send(8'h2E); send(8'h29);             expect_(16'hC040, 16'h0000);
        send(8'h1E);                          expect_(16'hC040, 16'h8000);   // 2
        send(8'h15);                          expect_(16'hC040, 16'h8040);   // Q: armor
        ena = 0;                              expect_(16'h0000, 16'h0000);
        ena = 1;                              expect_(16'h0000, 16'h0000);
        $display("%s", errors ? "FAIL" : "PASS");
        if (errors) $fatal(1);
        $finish;
    end
endmodule
