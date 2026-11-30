`default_nettype none
module mux_1b (
	input wire sel,
	input wire [31:0] in_1,
	input wire [31:0] in_2,
	output wire [31:0] out
);
	reg [31:0] out_int = 32'b0;
	assign out = out_int;
	always @(*) begin
		if (sel) begin
			out_int <= in_1;
		end else begin
			out_int <= in_2;
		end
	end
endmodule

module mux_c (
	input wire sel,
	input wire in_1,
	input wire in_2,
	output wire out
);
	reg out_int = 0;
	assign out = out_int;
	always @(*) begin
		if (sel) begin
			out_int <= in_1;
		end else begin
			out_int <= in_2;
		end
	end
endmodule

module mux_2b (
	input wire [1:0] sel,
	input wire [31:0] in_1,
	input wire [31:0] in_2,
	input wire [31:0] in_3,
	input wire [31:0] in_4,
	output wire [31:0] out
);
	reg [31:0] out_int = 32'b0;
	assign out = out_int;
	always @(*) begin
		case (sel)
		2'b00: begin
			out_int <= in_1;
		end
		2'b01: begin
			out_int <= in_2;
		end
		2'b10: begin
			out_int <= in_3;
		end
		2'b11: begin
			out_int <= in_4;
		end
		endcase
	end
endmodule

module rff (
	input wire d,
	input wire clk,
	input wire clr,
	output reg q
);

always @(posedge clk or posedge clr) begin
	if (clr) begin
		q <= 0;
	end else begin
		q <= d;
	end
end
endmodule



module ahb_test
(
	input wire [31:0] mem_addr,
	input wire [31:0] din, 
	input wire mem_ws, mem_rs, ifetch,
	input wire [2:0] load_store_ctrl,
	input wire HCLK, HRESETn, HREADY, HRESP,
	input wire [31:0] HRDATA,
	output reg [31:0] HADDR,
	output reg [31:0] HWDATA,
	output reg [1:0] HSIZE,
	output reg [1:0] HTRANS,
	output reg HWRITE,
	output wire [31:0] dout_ext
);
	wire [31:0] dout = HRDATA;
	wire [15:0] load_halfword = mem_addr[1] ? dout[31:16] : dout[15:0];
   wire [7:0] load_byte = mem_addr[0] ? load_halfword[15:8] : load_halfword[7:0];
	wire mem_byteaccess = (load_store_ctrl[1:0] == 2'b00);
	wire mem_halfwordaccess = (load_store_ctrl[1:0] == 2'b01);
	wire load_sign = !load_store_ctrl[2] & (mem_byteaccess ? load_byte[7] : load_halfword[15]);
	wire [31:0] load_data =  mem_byteaccess ? {{24{load_sign}}, load_byte} :
	mem_halfwordaccess ? {{16{load_sign}}, load_halfword} :
	dout;
	
	assign dout_ext = ifetch ? HRDATA : load_data;
	
	localparam init = 0;
	localparam wr1 = 1;
	localparam wr2 = 2;
	localparam rr1 = 3;
	
	wire [1:0] size = ifetch ? 2'b10 : load_store_ctrl[1:0];
	
	reg [1:0] state = init;
	reg [1:0] next_state;
	
	
	
	always @(posedge HCLK or negedge HRESETn) begin
	if (!HRESETn) begin
			state <= init;
	end else begin
	state <= next_state;
		case (state)
		init: begin
			HADDR <= 0;
			HWRITE <= 0;
			HSIZE[1:0] <= 2'b00;
			HTRANS <= 2'b00;
			HWDATA <= 0;
		end
		wr1: begin
			HADDR <= mem_addr;
			HWRITE <= 1;
			HSIZE[1:0] <= size;
			HTRANS <= 2'b10;
		end
		wr2: begin
			HWDATA <= din;
		end
		rr1: begin
			HADDR <= mem_addr;
			HWRITE <= 0;
			HSIZE[1:0] <= size;
			HTRANS <= 2'b10;
		end
		endcase
	end
	end
	
	always @(*) begin
		if (!HRESETn) begin
		next_state = init;
		end else begin
		next_state = state;
		case (state)
		init: begin
			if ((mem_rs | mem_ws) & !mem_addr[13]) begin
				if (mem_ws) begin
					next_state = wr1;
				end else if (mem_rs) begin
					next_state = rr1;
				end
			end
		end
		wr1: begin
			next_state = wr2;
		end
		wr2: begin
			if (HREADY) begin
				next_state = init;
			end
		end
		rr1: begin
			if (HREADY) begin
				next_state = init;
			end
		end
		endcase
		end
	end
endmodule

module ahb_sram (
	input wire HCLK, HRESETn, 
	output wire HREADY, HRESP,
	output reg [31:0] HRDATA,
	input wire [31:0] HADDR,
	input wire [31:0] HWDATA,
	input wire [1:0] HSIZE,
	input wire [1:0] HTRANS,
	input wire HWRITE
);

	logic [3:0][7:0] ram[0:2047];
	
	initial begin
	// PLACE OBJECT CODE IN THIS FILE if compiling with quartus
	$readmemh("fw.bin", ram);
	end
	assign HRESP = 0;
	wire [31:0] mem_wdata;
	assign mem_wdata[7:0] = HWDATA[7:0];
	assign mem_wdata[15: 8] = HADDR[0] ? HWDATA[7:0] : HWDATA[15:8];
	assign mem_wdata[23:16] = HADDR[1] ? HWDATA[7:0] : HWDATA[23:16];
	assign mem_wdata[31:24] = HADDR[0] ? HWDATA[7:0] : HADDR[1] ? HWDATA[15:8] : HWDATA[31:24];
	
	wire [3:0] mem_wmask = 
	      HSIZE[1:0] == 2'b00 ?
	            (HADDR[1] ?
		          (HADDR[0] ? 4'b1000 : 4'b0100) :
		          (HADDR[0] ? 4'b0010 : 4'b0001)
                    ) :
	      HSIZE[1:0] == 2'b01 ?
	            (HADDR[1] ? 4'b1100 : 4'b0011) :
              4'b1111;
	reg w_wait = 0;
	reg ready = 0;
	assign HREADY = ready;
	always_ff@(posedge HCLK) begin
		if (!HRESETn) begin
			w_wait <= 0;
			ready <= 0;
		end else if (HTRANS[1]) begin
			if (HWRITE) begin
				if (w_wait) begin
				if(mem_wmask[0]) ram[HADDR[31:2]][0] <= mem_wdata[7:0];
				if(mem_wmask[1]) ram[HADDR[31:2]][1] <= mem_wdata[15:8];
				if(mem_wmask[2]) ram[HADDR[31:2]][2] <= mem_wdata[23:16];
				if(mem_wmask[3]) ram[HADDR[31:2]][3] <= mem_wdata[31:24];
				w_wait <= 0;
				ready <= 1;
				end else begin
				w_wait <= 1;
				end
			end else begin
				HRDATA <= ram[HADDR[31:2]];
				ready <= 1;
			end
		end else begin
			ready <= 0;
		end
	end

endmodule : ahb_sram

	

module w32 (
	input wire clk,
	input wire RESET,
	output reg [4:0] leds = 0,
	output wire txd
);
wire HREADY, HRESP, HREADY_m;
wire [31:0] HRDATA;
wire [31:0] HADDR;
wire [31:0] HWDATA;
wire [1:0] HSIZE;
wire [1:0] HTRANS;
wire HWRITE;
	// wire reset = !RESET;
	wire one = 1;
	wire resetff1;
	wire resetff2;
	wire reset = !resetff2;
	rff rff1 (one, clk, !RESET, resetff1);
	rff rff2 (resetff1, clk, !RESET, resetff2);
	wire [31:0] pc_out;
	wire [31:0] mem_addr;
	wire [31:0] mem_wdata;
	wire [31:0] mem_dout_ext;
	wire [31:0] mdr_out;
	wire [31:0] instr;
	wire [4:0] rs1id = instr[19:15];
	wire [4:0] rs2id = instr[24:20];
	wire [4:0] rdid = instr[11:7];
	wire [31:0] rs1;
	wire [31:0] rs2;
	wire [31:0] rd;
	wire [31:0] imm_out;
	wire [31:0] alu_in_port_1;
	wire [31:0] alu_in_port_2;
	wire [31:0] alu_out;
	wire [31:0] alu_out_buf;
	wire [31:0] pc_in;
	wire [31:0] pc_plus_4 = pc_out + 4;
	wire [31:0] muldiv_out;
	
	wire eq;
	wire ltu;
	wire lt;
	
	wire [3:0] alu_op;
	wire io = mem_addr[13];
	wire ram = !io;
	wire pc_ws;
	wire ifetch;
	wire mem_rs;
	wire mem_ws;
	wire reg_ws;
	wire ir_ws;
	wire [1:0] rwbdest;
	wire alu_in_a;
	wire [1:0] alu_in_b;
	wire pc_src;
	wire muldiv_en;
	wire muldiv_clr;
	wire muldiv_ready;
	
	wire uart_valid = io & mem_ws & mem_addr[3];
   wire uart_ready;
	
   wire [31:0] io_rdata = mem_addr[4] ? { 22'b0, !uart_ready, 9'b0} : 32'b0;
	wire [31:0] mdrin = ram ? mem_dout_ext : io_rdata;
	
	mux_c ready (io, one, HREADY, HREADY_m);
	
	corescore_emitter_uart #(
    .clk_freq_hz(50000000),
    .baud_rate(115200)
	 ) UART (
      .i_clk(clk),
      .i_rst(reset),
      .i_data(rs2[7:0]),
      .i_valid(uart_valid),
      .o_ready(uart_ready),
      .o_uart_tx(txd)
   );
	
	 always @(posedge clk) begin
      if(io & mem_ws & mem_addr[2]) begin
	 leds <= rs2;
      end
   end
	
	cont cont1 (
		.clk(clk),
		.reset(reset),
		.instr(instr),
		.eq(eq),
		.ltu(ltu),
		.lt(lt),
		.alu_op(alu_op),
		.pc_ws(pc_ws),
		.ifetch(ifetch),
		.mem_rs(mem_rs),
		.mem_ws(mem_ws),
		.reg_ws(reg_ws),
		.ir_ws(ir_ws),
		.rwbdest(rwbdest),
		.alu_in_a(alu_in_a),
		.alu_in_b(alu_in_b),
		.pc_src(pc_src),
		.muldiv_en(muldiv_en),
		.muldiv_clr(muldiv_clr),
		.muldiv_ready(muldiv_ready),
		.HREADY(HREADY_m)
	);
	
	mul_in muldiv1 (
	.clk(clk),
	.en(muldiv_en),
	.clr(muldiv_clr),
	.funct3(instr[14:12]),
	.rs1(rs1),
	.rs2(rs2),
	.out(muldiv_out),
	.ready(muldiv_ready)
	);


	pc pc1 (
		.clk(clk),
		.reset(reset),
		.pc_ws(pc_ws),
		.pc_in(pc_in),
		.pc_out(pc_out)
	);
	
	
	
	mux_1b inst_data (
		.sel(ifetch),
		.in_1(pc_out),
		.in_2(alu_out),
		.out(mem_addr)
	);


ahb_test a1(
		.mem_rs((ram & mem_rs)),
		.mem_ws((ram & mem_ws)),
		.ifetch(ifetch),
		.load_store_ctrl(instr[14:12]),
		.mem_addr(mem_addr),
		.din(rs2),
		.dout_ext(mem_dout_ext),
	.HCLK(clk),
	.HRESETn(resetff2),
	.HREADY(HREADY),
	.HRDATA(HRDATA),
	.HADDR(HADDR),
	.HWDATA(HWDATA),
	.HSIZE(HSIZE),
	.HTRANS(HTRANS),
	.HWRITE(HWRITE)
);

ahb_sram a2(
	.HCLK(clk),
	.HRESETn(resetff2),
	.HREADY(HREADY),
	.HRDATA(HRDATA),
	.HADDR(HADDR),
	.HWDATA(HWDATA),
	.HSIZE(HSIZE),
	.HTRANS(HTRANS),
	.HWRITE(HWRITE)
);
	/*ram_core ram1 (
		.clk(clk),
		.mem_rs((ram & mem_rs)),
		.mem_ws((ram & mem_ws)),
		.ifetch(ifetch),
		.load_store_ctrl(instr[14:12]),
		.mem_addr(mem_addr),
		.din(rs2),
		.dout_ext(mem_dout_ext)
	);*/
	
	ireg ireg1 (
		.clk(clk),
		.reset(reset),
		.ir_ws(ir_ws),
		.in(mem_dout_ext),
		.out(instr)
	);
	
	dreg mdr1 (
		.clk(clk),
		.reset(reset),
		.in(mdrin),
		.out(mdr_out)
	);
	
	mux_2b rwb (
		.sel(rwbdest),
		.in_1(alu_out_buf),
		.in_2(mdr_out),
		.in_3(pc_plus_4),
		.in_4(muldiv_out),
		.out(rd)
	);
	
	regfile reg1 (
		.clk(clk),
		.reset(reset),
		.rs1id(rs1id),
		.rs2id(rs2id),
		.rdid(rdid),
		.rd(rd),
		.reg_ws(reg_ws),
		.rs1(rs1),
		.rs2(rs2)
	);
	
	immgen imm1 (
		.instr(instr),
		.imm_out(imm_out)
	);
	
	alu_isel isel1 (
		.isel_a(alu_in_a),
		.isel_b(alu_in_b),
		.pc(pc_out),
		.rs1(rs1),
		.rs2(rs2),
		.imm(imm_out),
		.out_a(alu_in_port_1),
		.out_b(alu_in_port_2)
	);
	
	alu alu1 (
		.op(alu_op),
		.a(alu_in_port_1),
		.b(alu_in_port_2),
		.out(alu_out),
		.eq(eq),
		.ltu(ltu),
		.lt(lt)
	);
	
	dreg aluout1 (
		.clk(clk),
		.reset(reset),
		.in(alu_out),
		.out(alu_out_buf)
	);
	
	mux_1b pc_mux1 (
		.sel(pc_src),
		.in_1(alu_out_buf),
		.in_2(pc_plus_4),
		.out(pc_in)
	);
	
endmodule