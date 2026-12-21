module mul (
	input wire clk,
	input wire en,
	input wire clr,
	input wire [32:0] m,
	input wire [32:0] r,
	output wire [31:0] outl,
	output wire [31:0] outh,
	output wire ready
);
reg rd = 0;
wire [33:0] mse = {m[32], m};
reg [67:0] a = 0;
reg [67:0] s = 0;
reg [67:0] p = 0;
reg [5:0] cnt = 0;
assign outh = p[64:33];
assign outl = p[32:1];
assign ready = rd;
reg state = 0;
localparam add = 0;
localparam shift = 1;

always @(posedge clk) begin
	if (en) begin
		a      <= {mse, 34'b0};
		s      <= {-mse, 34'b0};
		p      <= {34'b0, r, 1'b0};
		cnt    <= 6'd0;
		state  <= add;
		rd     <= 1'b0;
	end else if (clr) begin
		a      <= 68'd0;
		s      <= 68'd0;
		p      <= 68'd0;
		cnt    <= 6'd0;
		state  <= add;
		rd     <= 1'b0;
	end else if (cnt < 6'd33) begin
		if (state == shift) begin
			p     <= {p[67], p[67:1]};
			cnt   <= cnt + 6'd1;
			state <= add;
		end else if (p[1:0] == 2'b01) begin
			p     <= p + a;
			state <= shift;
		end else if (p[1:0] == 2'b10) begin
			p     <= p + s;
			state <= shift;
		end else begin
			p     <= {p[67], p[67:1]};
			cnt   <= cnt + 6'd1;
			state <= add;
		end
	end else begin
		rd <= 1'b1;
	end
end

endmodule

module mul_in (
	input wire clk,
	input wire en,
	input wire clr,
	input wire [2:0] funct3,
	input wire [31:0] rs1,
	input wire [31:0] rs2,
	output wire [31:0] out,
	output wire ready
);
wire [32:0] m = (funct3[1] & funct3[0]) ? {1'b0, rs1} : {rs1[31], rs1};
wire [32:0] r = (funct3[1]) ? {1'b0, rs2} : {rs2[31], rs2};
wire [31:0] outl;
wire [31:0] outh;

assign out = (|funct3) ? outh : outl;



mul mul1 (
	.clk(clk),
	.en(en),
	.clr(clr),
	.m(m),
	.r(r),
	.outl(outl),
	.outh(outh),
	.ready(ready)
);

endmodule
