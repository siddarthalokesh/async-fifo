`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/28/2026 06:41:37 AM
// Design Name: 
// Module Name: tb_async_fifo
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


`timescale 1ns/1ps

module tb_async_fifo;

    parameter DEPTH = 8;
    parameter WIDTH = 8;

    reg                  wr_clk;
    reg                  rd_clk;
    reg                  wr_rst;
    reg                  rd_rst;
    reg                  wr_en;
    reg  [WIDTH-1:0]     wr_data;
    wire                 full;
    reg                  rd_en;
    wire [WIDTH-1:0]     rd_data;
    wire                 empty;

    integer i;

    // Scoreboard: expected data queue
    reg [WIDTH-1:0] expected_q [0:31];
    integer exp_wr_idx = 0;
    integer exp_rd_idx = 0;
    integer errors = 0;
    integer reads_done = 0;

    async_fifo #(.DEPTH(DEPTH), .WIDTH(WIDTH)) dut (
        .wr_clk  (wr_clk),
        .wr_rst  (wr_rst),
        .wr_en   (wr_en),
        .wr_data (wr_data),
        .full    (full),
        .rd_clk  (rd_clk),
        .rd_rst  (rd_rst),
        .rd_en   (rd_en),
        .rd_data (rd_data),
        .empty   (empty)
    );

    // ---- Two INDEPENDENT, UNRELATED clocks ----
    // Write clock: period 7ns  (~142.8 MHz)
    initial wr_clk = 0;
    always #3.5 wr_clk = ~wr_clk;

    // Read clock: period 13ns (~76.9 MHz) -- deliberately unrelated period/phase
    initial rd_clk = 0;
    always #6.5 rd_clk = ~rd_clk;

    // ---- Reset ----
    initial begin
        wr_rst = 1; rd_rst = 1;
        wr_en = 0; rd_en = 0; wr_data = 0;
        #20;
        wr_rst = 0; rd_rst = 0;
    end

    // ---- Write process: push 12 known values (more than depth, to test full) ----
    // NOTE: wr_en/wr_data change on the NEGEDGE, away from the DUT's posedge
    // sampling instant, to avoid a testbench race condition.
    initial begin
        wr_en = 0;
        wait(wr_rst == 0);
        @(negedge wr_clk);
        for (i = 0; i < 12; i = i + 1) begin
            while (full) @(negedge wr_clk); // respect full flag, checked safely off-edge
            wr_en   = 1;
            wr_data = i + 8'hA0;  // e.g. A0, A1, A2 ... easy to recognize
            expected_q[exp_wr_idx] = i + 8'hA0;
            exp_wr_idx = exp_wr_idx + 1;
            @(posedge wr_clk);   // the actual write happens here inside the DUT
            @(negedge wr_clk);
            wr_en = 0;
        end
        $display("[%0t] WRITE: all 12 values pushed", $time);
    end

    // ---- Read process: start reading a bit after writes begin, on unrelated clock ----
    initial begin
        rd_en = 0;
        wait(rd_rst == 0);
        #40; // let a few writes happen first, so we actually test the FULL condition
        forever begin
            @(negedge rd_clk);
            if (!empty)
                rd_en = 1;
            else
                rd_en = 0;
            @(posedge rd_clk); // the actual read/pointer-increment happens here
        end
    end

    // ---- Checker: sample rd_data one cycle after rd_en was asserted (registered read) ----
    reg rd_en_d;
    always @(posedge rd_clk) begin
        rd_en_d <= rd_en;
        if (rd_en_d) begin
            if (rd_data !== expected_q[exp_rd_idx]) begin
                $display("[%0t] MISMATCH at idx %0d: expected %h, got %h",
                          $time, exp_rd_idx, expected_q[exp_rd_idx], rd_data);
                errors = errors + 1;
            end else begin
                $display("[%0t] READ OK: idx %0d, data = %h", $time, exp_rd_idx, rd_data);
            end
            exp_rd_idx = exp_rd_idx + 1;
            reads_done = reads_done + 1;
        end
    end

    // ---- Monitor full/empty transitions ----
    always @(posedge full)  $display("[%0t] *** FULL asserted ***", $time);
    always @(negedge full)  $display("[%0t] --- full de-asserted ---", $time);
    always @(negedge empty) $display("[%0t] +++ FIFO no longer empty +++", $time);

    // ---- End of test ----
    initial begin
        #500;
        if (reads_done < 12)
            $display("[%0t] WARNING: only %0d of 12 reads completed", $time, reads_done);
        if (errors == 0)
            $display("\n===== TEST PASSED: all %0d reads matched expected data =====\n", reads_done);
        else
            $display("\n===== TEST FAILED: %0d mismatches =====\n", errors);
        $finish;
    end

    // Waveform dump
    initial begin
        $dumpfile("async_fifo.vcd");
        $dumpvars(0, tb_async_fifo);
    end

endmodule
