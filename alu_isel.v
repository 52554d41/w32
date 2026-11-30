module alu_isel (
	input wire isel_a,
	input wire [1:0] isel_b,
	input wire [31:0] pc,
	input wire [31:0] rs1,
	input wire [31:0] rs2,
	input wire [31:0] imm,
	output wire [31:0] out_a,
	output wire [31:0] out_b
);
reg [31:0] a = 32'b0;
reg [31:0] b = 32'b0;
assign out_a = a;
assign out_b = b;
wire [2:0] four = 3'b100;

localparam sel_rs2 = 2'b00;
localparam sel_four = 2'b01;
localparam sel_imm = 2'b10;

always @(*) begin
	if (isel_a) begin 
		a <= rs1;
	end else begin
		a <= pc;
	end
	case (isel_b)
	sel_rs2: begin
		b <= rs2;
	end
	sel_four: begin
		b[2:0] <= four;
		b[31:3] <= 29'b0;
	end
	sel_imm: begin
		b <= imm;
	end
	default: begin
		b[2:0] <= four;
		b[31:3] <= 29'b0;
	end
	endcase
end
	

endmodule