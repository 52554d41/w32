module ireg (
	input wire clk,
	input wire reset,
	input wire ir_ws,
	input wire [31:0] in,
	output wire [31:0] out
);
reg [31:0] instr = 32'b0;
assign out = instr;
always @(posedge clk) begin
	if (reset) begin
		instr <= 32'b0;
	end else if (ir_ws) begin
		instr <= in;
	end
end
endmodule