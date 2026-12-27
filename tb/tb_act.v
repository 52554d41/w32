`timescale 1ns/1ps

// Run ELF and check 0x100004 for status
// +IMAGE=<file> - ELF
// +SIG=<file> - sig output
// +BEGIN=<hex> - begin_signature address
// +END=<hex> - end_signature address
// +MAXCYC=<dec> - cycle timeout (default 50000000)


module tb_act;

    localparam integer RAM_WORDS  = 262144;
    localparam integer IO_SEL_BIT = 20;

    reg clk = 1'b0;
    reg RESET = 1'b0;           // active-low
    wire [4:0] leds;
    wire txd;

    w32 #(
        .RAM_WORDS  (RAM_WORDS),
        .IO_SEL_BIT (IO_SEL_BIT)
    ) dut (
        .clk   (clk),
        .RESET (RESET),
        .leds  (leds),
        .txd   (txd)
    );

    always #5 clk = ~clk;

    string image_file;
    string sig_file;
    reg [31:0] begin_sig;
    reg [31:0] end_sig;
    integer max_cyc;
    integer cyc;
    integer i;
    integer fd;
    reg halted;
    reg [4:0] halt_val;

    // Snoop UART writes
    always @(posedge clk) begin
        if (RESET && dut.uart_valid) begin
            $write("%c", dut.rs2[7:0]);
        end
    end

    initial begin
        image_file = "";
        sig_file   = "dut.sig";
        begin_sig  = 32'h0;
        end_sig    = 32'h0;
        max_cyc    = 50000000;
        halted     = 1'b0;
        halt_val   = 5'd0;

        if (!$value$plusargs("IMAGE=%s", image_file)) begin
            $display("TBACT_RESULT: FAIL (no +IMAGE)");
            $finish;
        end
        if (!$value$plusargs("SIG=%s", sig_file)) sig_file = "dut.sig";
        if (!$value$plusargs("BEGIN=%h", begin_sig)) begin_sig = 32'h0;
        if (!$value$plusargs("END=%h", end_sig)) end_sig = 32'h0;
        if (!$value$plusargs("MAXCYC=%d", max_cyc)) max_cyc = 50000000;

        #1;
        for (i = 0; i < RAM_WORDS; i = i + 1) begin
            dut.a2.ram[i] = 32'b0;
        end
        $readmemh(image_file, dut.a2.ram);

        // Assert reset, then release it.
        RESET = 1'b0;
        repeat (8) @(posedge clk);
        RESET = 1'b1;

        cyc = 0;
        while (!halted && cyc < max_cyc) begin
            @(posedge clk);
            cyc = cyc + 1;
            if (leds != 5'd0) begin
                halted   = 1'b1;
                halt_val = leds;
            end
        end

        // Dump the signature region
        fd = $fopen(sig_file, "w");
        if (end_sig > begin_sig) begin
            for (i = begin_sig; i < end_sig; i = i + 4) begin
                $fwrite(fd, "%08h\n", dut.a2.ram[i >> 2]);
            end
        end
        $fclose(fd);

        if (halted && halt_val == 5'd1) begin
            $display("RESULT: PASS cyc=%0d", cyc);
        end else if (halted && halt_val == 5'd3) begin
            $display("RESULT: FAIL_HALT cyc=%0d", cyc);
        end else if (halted) begin
            $display("RESULT: FAIL_HALT leds=%0d cyc=%0d", halt_val, cyc);
        end else begin
            $display("RESULT: TIMEOUT cyc=%0d pc=%08h", cyc, dut.pc1.pc);
        end
        $finish;
    end

endmodule
