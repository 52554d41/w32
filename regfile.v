module regfile (
	input wire clk,
	input wire reset,
	input wire [4:0] rs1id,
	input wire [4:0] rs2id,
	input wire [4:0] rdid,
	input wire [31:0] rd,
	input wire reg_ws,
	output reg [31:0] rs1,
	output reg [31:0] rs2,
	output reg [4:0] led
);

reg [31:0] regs [0:31];
integer i = 0;
initial begin
$readmemh("reg.bin", regs);
end

always @(posedge clk) begin
	if (reg_ws & (|rdid)) begin
		regs[rdid] <= rd;
	end
	rs1 <= regs[rs1id];
	rs2 <= regs[rs2id];
	led <= regs[10][4:0];
end

endmodule



