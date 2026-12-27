module div (
	input wire clk,
	input wire en,
	input wire clr,
	input wire [31:0] a,
	input wire [31:0] b,
	output wire [31:0] q,
	output wire [31:0] r,
	output wire ready
);
reg [31:0] rem = 0;
reg [31:0] quo = 0;
reg [31:0] dvs = 0;
reg [5:0]  cnt = 0;

localparam IDLE = 2'd0;
localparam RUN  = 2'd1;
localparam DONE = 2'd2;
reg [1:0] state = IDLE;

wire [32:0] rem_shift = {rem, quo[31]};
wire [32:0] dvs_ext   = {1'b0, dvs};
wire        ge        = (rem_shift >= dvs_ext);
wire [32:0] rem_sub   = rem_shift - dvs_ext;

assign q     = quo;
assign r     = rem;
assign ready = (state == DONE);

always @(posedge clk) begin
	if (en) begin
		rem   <= 32'd0;
		quo   <= a;
		dvs   <= b;
		cnt   <= 6'd32;
		state <= RUN;
	end else if (clr) begin
		rem   <= 32'd0;
		quo   <= 32'd0;
		dvs   <= 32'd0;
		cnt   <= 6'd0;
		state <= IDLE;
	end else begin
		case (state)
		RUN: begin
			if (cnt != 6'd0) begin
				rem <= ge ? rem_sub[31:0] : rem_shift[31:0];
				quo <= {quo[30:0], ge};
				cnt <= cnt - 6'd1;
				if (cnt == 6'd1) state <= DONE;
			end else begin
				state <= DONE;
			end
		end
		default: begin
			state <= state;
		end
		endcase
	end
end

endmodule

module div_in (
	input wire clk,
	input wire en,
	input wire clr,
	input wire [2:0] funct3,
	input wire [31:0] rs1,
	input wire [31:0] rs2,
	output wire [31:0] out,
	output wire ready
);
// funct3[1:0]: 00 DIV, 01 DIVU, 10 REM, 11 REMU
wire is_rem      = funct3[1];
wire is_unsigned = funct3[0];
wire a_neg       = !is_unsigned & rs1[31];
wire b_neg       = !is_unsigned & rs2[31];
wire [31:0] abs_a = a_neg ? -rs1 : rs1;
wire [31:0] abs_b = b_neg ? -rs2 : rs2;

wire [31:0] q_abs;
wire [31:0] r_abs;
wire core_ready;

div div1 (
	.clk(clk),
	.en(en),
	.clr(clr),
	.a(abs_a),
	.b(abs_b),
	.q(q_abs),
	.r(r_abs),
	.ready(core_ready)
);

wire [31:0] q_signed = (a_neg ^ b_neg) ? -q_abs : q_abs;
wire [31:0] r_signed = a_neg ? -r_abs : r_abs;

wire [31:0] normal_res = is_rem ? (is_unsigned ? r_abs : r_signed)
                                : (is_unsigned ? q_abs : q_signed);

// division corner cases
wire div_by_zero = (rs2 == 32'd0);
wire signed_ovf  = !is_unsigned & (rs1 == 32'h80000000) & (rs2 == 32'hFFFFFFFF);

wire [31:0] dz_res  = is_rem ? rs1 : 32'hFFFFFFFF;
wire [31:0] ovf_res = is_rem ? 32'd0 : 32'h80000000;

assign out   = div_by_zero ? dz_res : (signed_ovf ? ovf_res : normal_res);
assign ready = core_ready;

endmodule
