module dreg (
	input wire clk,
	input wire reset,
	input wire [31:0] in,
	output wire [31:0] out
);
reg [31:0] data = 32'b0;
assign out = data;
always @(posedge clk) begin
	if (reset) begin
		data <= 32'b0;
	end else begin 
	data <= in;
	end
end
endmodule