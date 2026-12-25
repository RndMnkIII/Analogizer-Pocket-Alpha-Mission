// am_speed: boots into NTSC, switches on request, holds writes through waitrequest.
`timescale 1ns/1ps
module tb;
    reg clk = 0; always #6.734 clk = ~clk;
    reg locked = 0, want_native = 0, waitreq = 0;
    wire native, busy, mrst, wr; wire [5:0] addr; wire [31:0] data;
    am_speed #(.K_NATIVE(32'hAAAA0001), .K_NTSC(32'h55550002), .SETTLE(100)) dut (
        .clk(clk), .locked(locked), .want_native(want_native), .native(native), .busy(busy),
        .mgmt_reset(mrst), .mgmt_write(wr), .mgmt_address(addr), .mgmt_writedata(data), .mgmt_waitrequest(waitreq));

    // slave: every write is accepted after a few busy cycles; START keeps it busy longer
    integer n = 0, stall = 3, errors = 0; reg [31:0] k = 0;
    reg [5:0] a [0:15]; reg [31:0] d [0:15];
    always @(posedge clk) begin
        if (stall > 0) stall <= stall - 1;
        if (wr && !waitreq) begin
            a[n] <= addr; d[n] <= data; n <= n + 1; stall <= addr == 6'd2 ? 500 : 3;
            if (addr == 6'd7) k <= data;
        end
    end
    always @* waitreq = stall > 0;

    task check(input bit c, input string s); if (!c) begin errors++; $display("FAIL: %s", s); end endtask
    task run_switch(input [31:0] kv, input bit nat);
        integer i0;
        i0 = 0;
        while (busy && i0 < 5000) begin @(negedge clk); i0++; end
        check(!busy, "stays busy");
        check(n % 3 == 0 && a[n-3] == 0 && a[n-2] == 7 && a[n-1] == 2, "write sequence");
        check(k == kv && native == nat && stall == 0, "K / speed");
    endtask

    initial begin
        repeat (200) @(negedge clk);
        check(busy && n == 0, "no writes before lock");
        locked = 1; repeat (3) @(negedge clk); run_switch(32'h55550002, 0); check(n == 3, "boot writes");
        want_native = 1; #1; check(busy, "busy at once"); repeat (3) @(negedge clk); run_switch(32'hAAAA0001, 1);
        want_native = 0; repeat (3) @(negedge clk); run_switch(32'h55550002, 0); check(n == 9, "write count");
        if (errors != 0) $fatal(1, "FAIL");
        $display("PASS");
        $finish;
    end
endmodule
