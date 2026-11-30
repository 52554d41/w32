module immgen (
	input wire [31:0] instr,
	output wire [31:0] imm_out
);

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
	
	wire [31:0] Iimm = {{21{instr[31]}}, instr[30:20]};
	wire [31:0] Simm = {{21{instr[31]}}, instr[30:25],instr[11:7]};
	wire [31:0] Uimm = {instr[31], instr[30:12], {12{1'b0}}};
	wire [31:0] Bimm = {{20{instr[31]}}, instr[7],instr[30:25],instr[11:8],1'b0};
	wire [31:0] Jimm = {{12{instr[31]}}, instr[19:12],instr[20],instr[30:21],1'b0};
	
	reg [31:0] imm_out_int = 32'b0;
	assign imm_out = imm_out_int;
	
	always @(*) begin
		case (instr[6:0])
			isALUimm: begin
				imm_out_int <= Iimm;
			end
			isBranch: begin
				imm_out_int <= Bimm;
			end
			isJAL: begin
				imm_out_int <= Jimm;
			end
			isJALR: begin
				imm_out_int <= Iimm;
			end
			isLUI: begin
				imm_out_int <= Uimm;
			end
			isAUIPC: begin
				imm_out_int <= Uimm;
			end
			isLoad: begin
				imm_out_int <= Iimm;
			end
			isStore: begin
				imm_out_int <= Simm;
			end
			default: begin
				imm_out_int <= Iimm;
			end
		endcase
	end

endmodule