

module cont (
	input wire clk,
	input wire reset,
	input wire [31:0] instr,
	input wire eq,
	input wire ltu,
	input wire lt,
	input wire muldiv_ready,
	input wire HREADY,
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
	output wire pc_src,
	output wire muldiv_en,
	output wire muldiv_clr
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
	
	localparam fetch = 0;
	localparam decode = 1;
	localparam execute = 2;
	localparam rwb = 3;
	localparam branch = 4;
	localparam memacc = 5;
	localparam memread_1 = 6;
	localparam memread_2 = 7;
	localparam memwrite_1 = 8;
	localparam wait_mem = 9;
	localparam state_halt = 10;
	localparam state_reset = 11;
	localparam muldiv1 = 12;
	localparam muldiv2 = 13;
	localparam muldivwb = 14;
	localparam memwrite_2 = 15;
	
	localparam rwb_aluout = 2'b00;
	localparam rwb_mem = 2'b01;
	localparam rwb_pc = 2'b10;
	localparam rwb_muldiv = 2'b11;
	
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
	reg pc_src_int;
	reg muldiv_en_int;
	reg muldiv_clr_int;
	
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
	
	reg [1:0] test = 3;
	reg [3:0] state = fetch;
	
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
			if (HREADY) begin
			state <= wait_mem;
			end
		end
		wait_mem: begin
			if (HREADY) begin
			state <= decode;
			end
		end
		decode: begin
			if (instr[6:0] == isLoad) begin
				state <= memacc;
			end else if (instr[6:0] == isStore) begin
				state <= memacc;
			end else if (instr[6:0] == isBranch) begin
				state <= branch;
			end else if ((instr[6:0] == isALUreg) & (instr[25])) begin
				state <= muldiv1;
			end else begin
			state <= execute;
			end
		end
		execute: begin
			state <= rwb;
		end
		muldiv1: begin
			state <= muldiv2;
		end
		muldiv2: begin
			if (muldiv_ready) begin
				state <= muldivwb;
			end
		end
		muldivwb: begin
			state <= fetch;
		end
		rwb: begin
			state <= fetch;
		end
		branch: begin
			state <= fetch;
		end
		memacc: begin
			state <= (instr[6:0] == isLoad) ? memread_1 : 
						(instr[6:0] == isStore) ? memwrite_1 :
						fetch;
		end
		memread_1: begin
			if (HREADY) begin
			state <= memread_2;
			end
		end
		memread_2: begin
			state <= fetch;
		end
		memwrite_1: begin
			if (HREADY) begin
			state <= memwrite_2;
			end
		end
		memwrite_2: begin
			state <= fetch;
		end
		default: begin
			state <= fetch;
		end
		endcase
		end
	end
	
	always @(state or instr or eq or ltu or lt or muldiv_ready) begin
			reg_ws_int = 0;
			mem_ws_int = 0;
			rwbdest_int = 0;
			alu_in_a_int = 0;
			alu_in_b_int = 1;
			alu_op_int = 0;
			pc_src_int = 0;
			pc_ws_int = 0;
			ifetch_int = 0;
			mem_rs_int = 0;
			ir_ws_int = 0;
			mdr_ws_int = 0;
			alu_out_ws_int = 0;
			halt = 0;
			muldiv_en_int = 0;
			muldiv_clr_int = 0;
		case (state)
		state_reset: begin
			halt = 0;
		end
		fetch: begin
			reg_ws_int = 0;
			mem_ws_int = 0;
			rwbdest_int = 0;
			alu_in_a_int = 0;
			alu_in_b_int = 1;
			alu_op_int = 0;
			pc_src_int = 0;
			pc_ws_int = 0;
			ifetch_int = 1;
			mem_rs_int = 1;
			ir_ws_int = 0;
			muldiv_en_int = 0;
			muldiv_clr_int = 0;
		end
		wait_mem: begin
			reg_ws_int = 0;
			mem_ws_int = 0;
			rwbdest_int = 0;
			alu_in_a_int = 0;
			alu_in_b_int = 1;
			alu_op_int = 0;
			pc_src_int = 0;
			pc_ws_int = 0;
			ifetch_int = 1;
			mem_rs_int = 0;
			ir_ws_int = 1;
		end
		decode: begin
			pc_ws_int = 0;
			mem_rs_int = 0;
			ir_ws_int = 0;
			ifetch_int = 1;
			alu_in_a_int = 0;
			alu_in_b_int = 2;
			alu_op_int = 0;
			mdr_ws_int = 1;
			alu_out_ws_int = 1;
		end
		execute: begin
		ir_ws_int = 0;
		ifetch_int = 1;
		pc_ws_int = 0;
			case (instr[6:0])
				isALUreg: begin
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
				end
				isALUimm: begin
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
				end
				isJAL: begin
					alu_in_a_int = 0;
					alu_in_b_int = 2;
					alu_op_int = 0;
				end
				isJALR: begin
					alu_in_a_int = 1;
					alu_in_b_int = 2;
					alu_op_int = 0;
				end
				isLUI: begin
					alu_in_a_int = 1;
					alu_in_b_int = 2;
					alu_op_int = 10;
				end
				isAUIPC: begin
					alu_in_a_int = 0;
					alu_in_b_int = 2;
					alu_op_int = 0;
				end
				isSYSTEM: begin
					halt = 1;
				end
				default: begin
					halt = 1;
				end
			endcase
		end
		muldiv1: begin
			muldiv_en_int = 1;
		end
		muldiv2: begin
			muldiv_en_int = 0;
		end
		muldivwb: begin
			ifetch_int = 1;
			pc_src_int = 0;
			reg_ws_int = 1;
			pc_ws_int = 1;
			rwbdest_int = rwb_muldiv;
			//muldiv_clr_int = 1;
		end
		rwb: begin
			ifetch_int = 1;
			pc_src_int = 0;
			reg_ws_int = 0;
			pc_ws_int = 1;
			case (instr[6:0])
			isALUreg: begin
				reg_ws_int = 1;
				rwbdest_int = rwb_aluout;
			end
			isALUimm: begin
				reg_ws_int = 1;
				rwbdest_int = rwb_aluout;
			end
			isJAL: begin
				reg_ws_int = 1;
				pc_src_int = 1;
				pc_ws_int = 1;
				rwbdest_int = rwb_pc;
			end
			isJALR: begin
				reg_ws_int = 1;
				pc_src_int = 1;
				pc_ws_int = 1;
				rwbdest_int = rwb_pc;
			end
			isLUI: begin
				reg_ws_int = 1;
				rwbdest_int = rwb_aluout;
			end
			isAUIPC: begin
				reg_ws_int = 1;
				rwbdest_int = rwb_aluout;
			end
			default: begin
				rwbdest_int = rwb_aluout;
			end
			endcase
		end
		branch: begin
		ifetch_int = 1;
			alu_in_a_int = 1;
			alu_in_b_int = 0;
			alu_op_int = 1;
			pc_src_int = 0;
			pc_ws_int = 1;
			if (instr[14:12] == 3'b000) begin
				if (eq) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else if (instr[14:12] == 3'b001) begin
				if (!eq) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else if (instr[14:12] == 3'b100) begin
				if (lt) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else if (instr[14:12] == 3'b101) begin
				if (eq | !lt) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else if (instr[14:12] == 3'b110) begin
				if (ltu) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else if (instr[14:12] == 3'b111) begin
				if (eq | !ltu) begin
					pc_src_int = 1;
					pc_ws_int = 1;
				end else begin
					pc_src_int = 0;
					pc_ws_int = 1;
				end
			end else begin
				pc_src_int = 0;
				pc_ws_int = 1;
			end
		end
		memacc: begin
			ifetch_int = 0;
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			reg_ws_int = 0;
		end
		memread_1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			ifetch_int = 0;
			mem_rs_int = 1;
			reg_ws_int = 0;
		end
		memread_2: begin
			mem_rs_int = 0;
			pc_src_int = 0;
			pc_ws_int = 1;
			ifetch_int = 1;
			reg_ws_int = 1;
			rwbdest_int = rwb_mem;
		end
		memwrite_1: begin
			alu_in_a_int = 1;
			alu_in_b_int = 2;
			alu_op_int = 0;
			pc_src_int = 0;
			ifetch_int = 0;
			mem_ws_int = 1;
			pc_ws_int = 0;
		end
		memwrite_2: begin
			pc_ws_int = 1;
		end
		default: begin
			halt = 1;
		end
		endcase
	end

endmodule

