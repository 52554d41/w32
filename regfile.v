module regfile (
	input  wire        clk,
	input  wire        reset,
	input  wire [4:0]  rs1id,
	input  wire [4:0]  rs2id,
	input  wire [4:0]  rdid,
	input  wire [31:0] rd,
	input  wire        reg_ws,
	output reg  [31:0] rs1,
	output reg  [31:0] rs2
);
	// Replicated 32x32 M9K arrays (synchronous read + synchronous write)
	(* ramstyle = "M9K" *) reg [31:0] regs_p1 [0:31];
	(* ramstyle = "M9K" *) reg [31:0] regs_p2 [0:31];

	// Resettable per-register valid bits in flip-flops
	reg [31:0] valid;

	// Pipeline read metadata to match 1-cycle M9K read latency
	reg [4:0]  rs1id_q;
	reg [4:0]  rs2id_q;
	reg        rs1_valid_q;
	reg        rs2_valid_q;
	reg [4:0]  rdid_q;
	reg [31:0] rd_q;
	reg        rd_wen_q;

	wire        rd_en = reg_ws && (|rdid);

	// Synchronous RAM read ports (no combinational read of regs_p1/regs_p2)
	reg [31:0] ram_q1;
	reg [31:0] ram_q2;

	always @(posedge clk) begin
		if (rd_en) begin
			regs_p1[rdid] <= rd;
			regs_p2[rdid] <= rd;
		end
		ram_q1 <= regs_p1[rs1id];
		ram_q2 <= regs_p2[rs2id];
	end

	always @(posedge clk) begin
		if (reset) begin
			valid       <= 32'b0;
			rs1id_q     <= 5'd0;
			rs2id_q     <= 5'd0;
			rs1_valid_q <= 1'b0;
			rs2_valid_q <= 1'b0;
			rdid_q      <= 5'd0;
			rd_q        <= 32'd0;
			rd_wen_q    <= 1'b0;
			rs1         <= 32'd0;
			rs2         <= 32'd0;
		end else begin
			if (rd_en) begin
				valid[rdid] <= 1'b1;
			end

			// Capture address/valid for the cycle ram_q1/ram_q2 become valid
			rs1id_q     <= rs1id;
			rs2id_q     <= rs2id;
			rs1_valid_q <= (rs1id == 5'd0) ? 1'b0 : (rd_en && (rdid == rs1id)) ? 1'b1 : valid[rs1id];
			rs2_valid_q <= (rs2id == 5'd0) ? 1'b0 : (rd_en && (rdid == rs2id)) ? 1'b1 : valid[rs2id];

			// Delay prior-cycle write for same-cycle M9K read-after-write bypass
			rdid_q      <= rdid;
			rd_q        <= rd;
			rd_wen_q    <= rd_en;

			// Output mux aligned with ram_q1 / ram_q2
			if (rs1id_q == 5'd0 || !rs1_valid_q)
				rs1 <= 32'd0;
			else if (rd_wen_q && (rdid_q == rs1id_q))
				rs1 <= rd_q;
			else
				rs1 <= ram_q1;

			if (rs2id_q == 5'd0 || !rs2_valid_q)
				rs2 <= 32'd0;
			else if (rd_wen_q && (rdid_q == rs2id_q))
				rs2 <= rd_q;
			else
				rs2 <= ram_q2;
		end
	end
endmodule

/* ff ver
module regfile (
	input wire clk,
	input wire reset,
	input wire [4:0] rs1id,
	input wire [4:0] rs2id,
	input wire [4:0] rdid,
	input wire [31:0] rd,
	input wire reg_ws,
	output reg [31:0] rs1,
	output reg [31:0] rs2
);
reg [31:0] regs [0:31];
integer i = 0;
always @(posedge clk) begin
	if (reset) begin
		for (i = 0; i < 32; i = i + 1) begin
			regs[i] <= 32'd0;
		end
		rs1 <= 32'd0;
		rs2 <= 32'd0;
	end else begin
		if (reg_ws && (|rdid)) begin
			regs[rdid] <= rd;
		end
		rs1 <= regs[rs1id];
		rs2 <= regs[rs2id];
	end
end

endmodule
*/
