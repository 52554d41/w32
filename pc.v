module pc (
	input wire clk,
	input wire reset,
	input wire pc_ws,
	input wire [31:0] pc_in,
	output wire [31:0] pc_out
);

reg [31:0] pc = 32'b0;
assign pc_out = pc;
always @(posedge clk) begin
	if (reset) begin
		pc <= 32'b0;
	end else if (pc_ws) begin
		pc <= pc_in;
	end
end

endmodule

