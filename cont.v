
module cont (
	input wire clk,
	input wire reset,
	input wire [31:0] instr,
	input wire eq,
	input wire ltu,
	input wire lt,
	input wire muldiv_ready,
	input wire HREADY,
	input wire csr_illegal,
	output wire [3:0] alu_op,
	output wire pc_ws,
	output wire ifetch,
	output wire mem_rs,
	output wire mem_ws,
	output wire reg_ws,
	output wire mdr_ws,
	output wire alu_out_ws,
	output wire ir_ws,
	output wire [1:0] rwbdest,
	output wire alu_in_a,
	output wire [1:0] alu_in_b,
	output wire [1:0] pc_src,
	output wire muldiv_en,
	output wire muldiv_clr,
	output wire csr_we,
	output wire csr_rd_sel,
	output wire trap,
	output wire [4:0] trap_cause,
	output wire mret
);
// fsm
   localparam isALUreg   = 7'b0110011;
   localparam isALUimm   = 7'b0010011;
   localparam isBranch   = 7'b1100011;
   localparam isJAL 		 = 7'b1101111;
   localparam isJALR 	 = 7'b1100111;
   localparam isLUI 		 = 7'b0110111;
   localparam isAUIPC 	 = 7'b0010111;
   localparam isLoad 	 = 7'b0000011;
   localparam isStore  	 = 7'b0100011;
   localparam isSYSTEM 	 = 7'b1110011;
   localparam isFENCE    = 7'b0001111;

	localparam fetch = 0;
	localparam decode = 1;
	localparam decode_wait = 16;
	localparam execute = 2;
	localparam branch = 3;
	localparam memread_1 = 4;
	localparam load_wait1 = 5;
	localparam load_wait2 = 6;
	localparam memwrite_1 = 7;
	localparam store_wait1 = 8;
	localparam store_wait2 = 9;
	localparam fetch_wait1 = 10;
	localparam fetch_wait2 = 11;
	localparam muldiv1 = 12;
	localparam muldiv2 = 13;
	localparam state_halt = 14;
	localparam state_reset = 15;

	localparam rwb_aluout = 2'b00;
	localparam rwb_mem = 2'b01;
	localparam rwb_pc = 2'b10;
	localparam rwb_muldiv = 2'b11;

	localparam pcsrc_plus4 = 2'b00;
	localparam pcsrc_alu_buf = 2'b01;
	localparam pcsrc_alu = 2'b10;
	localparam pcsrc_alu_lsb0 = 2'b11;

	// Instruction field aliases used by the legality checks below.
	wire [6:0] funct7 = instr[31:25];
	wire [2:0] funct3 = instr[14:12];

	wire alu_reg_valid = (funct7 == 7'b0000000) ||
	                     ((funct7 == 7'b0100000) && ((funct3 == 3'b000) || (funct3 == 3'b101))) ||
	                     (funct7 == 7'b0000001);
	wire alu_imm_valid = (funct3 == 3'b000) || (funct3 == 3'b010) || (funct3 == 3'b011) ||
	                     (funct3 == 3'b100) || (funct3 == 3'b110) || (funct3 == 3'b111) ||
	                     ((funct3 == 3'b001) && (funct7 == 7'b0000000)) ||
	                     ((funct3 == 3'b101) && ((funct7 == 7'b0000000) || (funct7 == 7'b0100000)));
	wire load_valid   = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010) ||
	                    (funct3 == 3'b100) || (funct3 == 3'b101);
	wire store_valid  = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b010);
	wire branch_valid = (funct3 == 3'b000) || (funct3 == 3'b001) || (funct3 == 3'b100) ||
	                    (funct3 == 3'b101) || (funct3 == 3'b110) || (funct3 == 3'b111);
	wire csr_f3_valid = (funct3 == 3'b001) || (funct3 == 3'b010) || (funct3 == 3'b011) ||
	                    (funct3 == 3'b101) || (funct3 == 3'b110) || (funct3 == 3'b111);

	reg [3:0] alu_op_int;
	reg pc_ws_int;
	reg ifetch_int;
	reg mem_rs_int;
	reg mem_ws_int;
	reg reg_ws_int;
	reg mdr_ws_int;
	reg alu_out_ws_int;
	reg ir_ws_int;
	reg [1:0] rwbdest_int;
	reg alu_in_a_int;
	reg [1:0] alu_in_b_int;
	reg [1:0] pc_src_int;
	reg muldiv_en_int;
	reg muldiv_clr_int;
	reg csr_we_int;
	reg csr_rd_sel_int;
	reg trap_int;
	reg [4:0] trap_cause_int;
	reg mret_int;

	reg halt = 0;

	assign alu_op = alu_op_int;
	assign pc_ws = pc_ws_int;
	assign ifetch = ifetch_int;
	assign mem_rs = mem_rs_int;
	assign mem_ws = mem_ws_int;
	assign reg_ws = reg_ws_int;
	assign mdr_ws = mdr_ws_int;
	assign alu_out_ws = alu_out_ws_int;
	assign ir_ws = ir_ws_int;
	assign rwbdest = rwbdest_int;
	assign alu_in_a = alu_in_a_int;
	assign alu_in_b = alu_in_b_int;
	assign pc_src = pc_src_int;
	assign muldiv_en = muldiv_en_int;
	assign muldiv_clr = muldiv_clr_int;
	assign csr_we = csr_we_int;
	assign csr_rd_sel = csr_rd_sel_int;
	assign trap = trap_int;
	assign trap_cause = trap_cause_int;
	assign mret = mret_int;

	reg [1:0] test = 3;
	reg [4:0] state = fetch;

	always @(posedge clk) begin
		if (reset) begin
			state <= state_reset;

		end else if (halt) begin
		 state <= state_halt;
		end else begin
		case (state)
		state_reset: begin
			state <= fetch;
		end
		state_halt: begin
			state <= state_halt;
		end
		fetch: begin
			state <= fetch_wait1;
		end
		fetch_wait1: begin
			state <= fetch_wait2;
		end
		fetch_wait2: begin
			state <= decode;
		end
		decode: begin
			state <= decode_wait;
		end
		decode_wait: begin
			if ((instr[6:0] == isLoad) && load_valid) begin
				state <= memread_1;
			end else if ((instr[6:0] == isStore) && store_valid) begin
				state <= memwrite_1;
			end else if ((instr[6:0] == isBranch) && branch_valid) begin
				state <= branch;
			end else if ((instr[6:0] == isALUreg) && (funct7 == 7'b0000001)) begin
				state <= muldiv1;
			end else begin
				state <= execute;
			end
		end
		execute: begin
			state <= fetch;
		end
		muldiv1: begin
			state <= muldiv2;
		end
		muldiv2: begin
			if (muldiv_ready) begin
				state <= fetch;
			end
		end
		branch: begin
			state <= fetch;
		end
		memread_1: begin
			state <= load_wait1;
		end
		load_wait1: begin
			state <= load_wait2;
		end
		load_wait2: begin
			state <= fetch;
		end
		memwrite_1: begin
			state <= store_wait1;
		end
		store_wait1: begin
			state <= store_wait2;
		end
		store_wait2: begin
			state <= fetch;
		end
		default: begin
			state <= fetch;
		end
		endcase
		end
	end

	always @(state or instr or eq or ltu or lt or muldiv_ready or csr_illegal) begin
			reg_ws_int = 0;
			mem_ws_int = 0;
			rwbdest_int = 0;
			alu_in_a_int = 0;
			alu_in_b_int = 1;
			alu_op_int = 0;
			pc_src_int = pcsrc_plus4;
			pc_ws_int = 0;
			ifetch_int = 0;
			mem_rs_int = 0;
			ir_ws_int = 0;
			mdr_ws_int = 0;
			alu_out_ws_int = 0;
			halt = 0;
			muldiv_en_int = 0;
			muldiv_clr_int = 0;
			csr_we_int = 0;
			csr_rd_sel_int = 0;
			trap_int = 0;
			trap_cause_int = 0;
			mret_int = 0;
		case (state)
		state_reset: begin
			halt = 0;
		end
		fetch: begin
			ifetch_int = 1;
			mem_rs_int = 1;
		end
		fetch_wait1: begin
		end
		fetch_wait2: begin
			ir_ws_int = 1;
		end
		decode: begin
			alu_in_a_int = 0;
			alu_in_b_int = 2;
			alu_op_int = 0;
			mdr_ws_int = 1;
			alu_out_ws_int = 1;
		end
		decode_wait: begin
			alu_in_a_int = 0;
			alu_in_b_int = 2;
			alu_op_int = 0;
			alu_out_ws_int = 1;
		end
		execute: begin
			case (instr[6:0])
				isALUreg: begin
					if (alu_reg_valid) begin
						alu_in_a_int = 1;
						alu_in_b_int = 0;
						case (instr[14:12])
							3'b000: begin
								if (instr[30]) begin
									alu_op_int = 1;
								end else begin
									alu_op_int = 0;
								end
							end
							3'b001: begin
								alu_op_int = 5;
							end
							3'b010: begin
								alu_op_int = 8;
							end
							3'b011: begin
								alu_op_int = 9;
							end
							3'b100: begin
								alu_op_int = 4;
							end
							3'b101: begin
								if (instr[30]) begin
									alu_op_int = 7;
								end else begin
									alu_op_int = 6;
								end
							end
							3'b110: begin
								alu_op_int = 3;
							end
							3'b111: begin
								alu_op_int = 2;
							end
						endcase
						reg_ws_int = 1;
						rwbdest_int = rwb_aluout;
						pc_ws_int = 1;
						pc_src_int = pcsrc_plus4;
					end else begin
						trap_int = 1;
						trap_cause_int = 5'd2;
						pc_ws_int = 1;
					end
				end
				isALUimm: begin
					if (alu_imm_valid) begin
						alu_in_a_int = 1;
						alu_in_b_int = 2;
						case (instr[14:12])
							3'b000: begin
								alu_op_int = 0;
							end
							3'b001: begin
								alu_op_int = 5;
							end
							3'b010: begin
								alu_op_int = 8;
							end
							3'b011: begin
								alu_op_int = 9;
							end
							3'b100: begin
								alu_op_int = 4;
							end
							3'b101: begin
								if (instr[30]) begin
									alu_op_int = 7;
								end else begin
									alu_op_int = 6;
								end
							end
							3'b110: begin
								alu_op_int = 3;
							end
							3'b111: begin
								alu_op_int = 2;
							end
						endcase
						reg_ws_int = 1;
						rwbdest_int = rwb_aluout;
						pc_ws_int = 1;
						pc_src_int = pcsrc_plus4;
					end else begin
						trap_int = 1;
						trap_cause_int = 5'd2;
						pc_ws_int = 1;
					end
				end
				isJAL: begin
					alu_in_a_int = 0;
					alu_in_b_int = 2;
					alu_op_int = 0;
					reg_ws_int = 1;
					rwbdest_int = rwb_pc;
					pc_ws_int = 1;
					pc_src_int = pcsrc_alu;
				end
				isJALR: begin
					alu_in_a_int = 1;
					alu_in_b_int = 2;
					alu_op_int = 0;
					reg_ws_int = 1;
					rwbdest_int = rwb_pc;
					pc_ws_int = 1;
					pc_src_int = pcsrc_alu_lsb0;
				end
				isLUI: begin
					alu_in_a_int = 1;
					alu_in_b_int = 2;
					alu_op_int = 10;
					reg_ws_int = 1;
					rwbdest_int = rwb_aluout;
					pc_ws_int = 1;
					pc_src_int = pcsrc_plus4;
				end
				isAUIPC: begin
					alu_in_a_int = 0;
					alu_in_b_int = 2;
					alu_op_int = 0;
					reg_ws_int = 1;
					rwbdest_int = rwb_aluout;
					pc_ws_int = 1;
					pc_src_int = pcsrc_plus4;
				end
				isSYSTEM: begin
					if (funct3 == 3'b000) begin
						if (instr == 32'h00000073) begin
							// ECALL from M-mode: cause 11
							trap_int = 1;
							trap_cause_int = 5'd11;
							pc_ws_int = 1;
						end else if (instr == 32'h00100073) begin
							// EBREAK: cause 3
							trap_int = 1;
							trap_cause_int = 5'd3;
							pc_ws_int = 1;
						end else if (instr == 32'h30200073) begin
							// MRET
							mret_int = 1;
							pc_ws_int = 1;
						end else if (instr == 32'h10500073) begin
							// WFI treated as a NOP
							pc_ws_int = 1;
							pc_src_int = pcsrc_plus4;
						end else begin
							trap_int = 1;
							trap_cause_int = 5'd2;
							pc_ws_int = 1;
						end
					end else if (csr_f3_valid) begin
						if (csr_illegal) begin
							trap_int = 1;
							trap_cause_int = 5'd2;
							pc_ws_int = 1;
						end else begin
							csr_rd_sel_int = 1;
							reg_ws_int = 1;
							// CSRRW/CSRRWI always write; CSRRS/CSRRC/
							// CSRRSI/CSRRCI only write when rs1/zimm != 0.
							csr_we_int = (instr[13:12] == 2'b01) ? 1'b1 : (instr[19:15] != 5'd0);
							pc_ws_int = 1;
							pc_src_int = pcsrc_plus4;
						end
					end else begin
						trap_int = 1;
						trap_cause_int = 5'd2;
						pc_ws_int = 1;
					end
				end
				isFENCE: begin
					// FENCE and FENCE.I are no-ops on this in-order, non-pipelined core
					if ((funct3 == 3'b000) || (funct3 == 3'b001)) begin
						pc_ws_int = 1;
						pc_src_int = pcsrc_plus4;
					end else begin
						trap_int = 1;
						trap_cause_int = 5'd2;
						pc_ws_int = 1;
					end
				end
				default: begin
					trap_int = 1;
					trap_cause_int = 5'd2;
					pc_ws_int = 1;
				end
			endcase
		end
		muldiv1: begin
			muldiv_en_int = 1;
		end
		muldiv2: begin
			muldiv_en_int = 0;
			if (muldiv_ready) begin
				reg_ws_int = 1;
				rwbdest_int = rwb_muldiv;
				pc_ws_int = 1;
				pc_src_int = pcsrc_plus4;
			end
		end
		branch: begin
			alu_in_a_int = 1;
			alu_in_b_int = 0;
			alu_op_int = 1;
			pc_src_int = pcsrc_plus4;
			pc_ws_int = 1;
			if (instr[14:12] == 3'b000) begin
				if (eq) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end else if (instr[14:12] == 3'b001) begin
				if (!eq) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end else if (instr[14:12] == 3'b100) begin
				if (lt) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end else if (instr[14:12] == 3'b101) begin
				if (eq | !lt) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end else if (instr[14:12] == 3'b110) begin
				if (ltu) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end else if (instr[14:12] == 3'b111) begin
				if (eq | !ltu) begin
					pc_src_int = pcsrc_alu_buf;
				end
			end
		end
		memread_1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			mem_rs_int = 1;
		end
		load_wait1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
		end
		load_wait2: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			reg_ws_int = 1;
			rwbdest_int = rwb_mem;
			pc_ws_int = 1;
			pc_src_int = pcsrc_plus4;
		end
		memwrite_1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			mem_ws_int = 1;
		end
		store_wait1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
		end
		store_wait2: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			pc_ws_int = 1;
			pc_src_int = pcsrc_plus4;
		end
		default: begin
			halt = 1;
		end
		endcase
	end

endmodule
