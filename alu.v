module alu (
	input wire [3:0] op,
	input wire [31:0] a,
	input wire [31:0] b,
	output reg [31:0] out,
	output wire eq,
	output wire ltu,
	output wire lt
);
// cmp = sub
localparam add = 4'b0000;   // 0
localparam sub = 4'b0001;   // 1
localparam and32 = 4'b0010; // 2
localparam or32  = 4'b0011; // 3
localparam xor32 = 4'b0100; // 4
localparam lls = 4'b0101;	 // 5
localparam lrs = 4'b0110;	 // 6
localparam ars = 4'b0111;	 // 7
localparam slt = 4'b1000;	 // 8
localparam sltu = 4'b1001;	 // 9
localparam lui = 4'b1010;	 // 10

wire [31:0] aluplus = a + b;
wire [32:0] aluminus = {1'b0, a} - {1'b0, b};
// true when op = sub
assign eq = (aluminus[31:0] == 0);
assign ltu = aluminus[32];
assign lt = (a[31] ^ b[31]) ? a[31] : aluminus[32];

always @(*) begin
	case (op)
	add: begin
		out = aluplus;
	end
	sub: begin
		out = aluminus[31:0];
	end
	and32: begin
		out = a & b;
	end
	or32: begin
		out = a | b;
	end
	xor32: begin
		out = a ^ b;
	end
	lls: begin
		out = a << b[4:0];
	end
	lrs: begin
		out = a >> b[4:0];
	end
	ars: begin
		out = $signed(a) >>> b[4:0];
	end
	slt: begin
		out = {30'b0, lt};
	end
	sltu: begin
		out = {30'b0, ltu};
	end
	lui: begin
		out = b;
	end
	default: begin
		out = aluplus;
	end
	endcase
end
endmodule
