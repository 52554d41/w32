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

always @(posedge clk) begin
	if (reset) begin
		for (i = 0; i < 32; i = i + 1) begin
			regs[i] <= 32'd0;
		end
		rs1 <= 32'd0;
		rs2 <= 32'd0;
		led <= 5'd0;
	end else begin
		if (reg_ws && (|rdid)) begin
			regs[rdid] <= rd;
		end
		rs1 <= regs[rs1id];
		rs2 <= regs[rs2id];
		led <= regs[10][4:0];
	end
end

endmodule


