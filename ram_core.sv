/*
module ram_core (
	input wire clk,
	input wire [3:0] mem_wmask,
	input wire [31:0] mem_addr,
	input wire [31:0] din,
	output wire [31:0] dout
);

reg [29:0] word_addr;
reg [31:0] mem [0:16];
initial begin : INIT
$readmemh("fw.bin", mem);
end

always @(posedge clk) begin
	if(mem_wmask[0]) begin
		mem[word_addr][7:0] <= din[7:0];
	end
	if(mem_wmask[1]) begin
		mem[word_addr][15:8] <= din[15:8];
	end
	if(mem_wmask[2]) begin
		mem[word_addr][23:16] <= din[23:16];
	end
	if(mem_wmask[3]) begin
		mem[word_addr][31:24] <= din[31:24];
	end
	word_addr <= mem_addr[31:2];
end
assign dout = mem[word_addr];
endmodule
*/

// To infer mixed-width RAMs, Quartus Prime requires multidimensional array support only
// available in SystemVerilog.  See the SystemVerilog templates.

// Both Xilinx and Altera support inferring dual-port RAMs with mixed-width ports (e.g. Port A views a memory as 512×36, while Port B views the exact same memory as 1024×18). 
// Xilinx supports this in VHDL and Verilog. Altera supports this in VHDL and SystemVerilog (but not plain Verilog).

// Quartus Prime SystemVerilog Template
//
// Simple Dual-Port RAM with different read/write addresses and single read/write clock
// and with a control for writing single bytes into the memory word; byte enable

module ram_core
( 
	input wire [31:0] mem_addr,
	input wire [31:0] din, 
	input wire mem_ws, clk, mem_rs, ifetch,
	input wire [2:0] load_store_ctrl,
	output reg [31:0] dout_ext
);


	// use a multi-dimensional packed array to model individual bytes within the word
	logic [3:0][7:0] ram[0:2047];
	
	initial begin
	$readmemh("fw.bin", ram);
	end
	
				  
	reg [31:0] dout = 0;
	wire [15:0] load_halfword = mem_addr[1] ? dout[31:16] : dout[15:0];
   wire [7:0] load_byte = mem_addr[0] ? load_halfword[15:8] : load_halfword[7:0];
	wire mem_byteaccess = (load_store_ctrl[1:0] == 2'b00);
	wire mem_halfwordaccess = (load_store_ctrl[1:0] == 2'b01);
	wire load_sign = !load_store_ctrl[2] & (mem_byteaccess ? load_byte[7] : load_halfword[15]);
	wire [31:0] load_data =  mem_byteaccess ? {{24{load_sign}}, load_byte} :
	mem_halfwordaccess ? {{16{load_sign}}, load_halfword} :
	dout;
	
	assign dout_ext = ifetch ? dout : load_data; // in case of misaligned jump
	
	wire [31:0] mem_wdata;
	assign mem_wdata[7:0] = din[7:0];
   assign mem_wdata[15: 8] = mem_addr[0] ? din[7:0] : din[15:8];
   assign mem_wdata[23:16] = mem_addr[1] ? din[7:0] : din[23:16];
   assign mem_wdata[31:24] = mem_addr[0] ? din[7:0] : mem_addr[1] ? din[15:8] : din[31:24];
	
	wire [3:0] mem_wmask = 
	      mem_byteaccess ?
	            (mem_addr[1] ?
		          (mem_addr[0] ? 4'b1000 : 4'b0100) :
		          (mem_addr[0] ? 4'b0010 : 4'b0001)
                    ) :
	      mem_halfwordaccess ?
	            (mem_addr[1] ? 4'b1100 : 4'b0011) :
              4'b1111;
	
	always_ff@(posedge clk)
	
	begin
		if(mem_ws) begin
		// edit this code if using other than four bytes per word
			if(mem_wmask[0]) ram[mem_addr[31:2]][0] <= mem_wdata[7:0];
			if(mem_wmask[1]) ram[mem_addr[31:2]][1] <= mem_wdata[15:8];
			if(mem_wmask[2]) ram[mem_addr[31:2]][2] <= mem_wdata[23:16];
			if(mem_wmask[3]) ram[mem_addr[31:2]][3] <= mem_wdata[31:24];
		end
			dout <= ram[mem_addr[31:2]];
		end

endmodule : ram_core
