module ram_ctl (
	input wire clk,
	input wire mem_rs,
	input wire mem_ws,
	input wire ifetch,
	input wire [2:0] load_store_ctrl,
	input wire [31:0] mem_addr,
	input wire [31:0] din,
	output wire [31:0] dout_ext
);
	// ifetch = 0 > ls
	// load_store_ctrl valid
	wire [31:0] dout;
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
	
	ram_core ram1 (
		.clk(clk),
		.we(mem_ws),
		.mem_rs(mem_rs),
		.mem_wmask(mem_wmask),
		.mem_addr(mem_addr),
		.din(mem_wdata),
		.dout(dout)
	);
	
endmodule