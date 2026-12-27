`default_nettype wire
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



module ahb_test #(
    // Address bit that selects IO instead of RAM (mem_addr[IO_SEL_BIT] == 1 -> IO)
    parameter IO_SEL_BIT = 13
) (
    input  logic [31:0] mem_addr,
    input  logic [31:0] din,
    input  logic        mem_ws,
    input  logic        mem_rs,
    input  logic        ifetch,
    input  logic [2:0]  load_store_ctrl,
    input  logic        HCLK,
    input  logic        HRESETn,
    input  logic        HREADY,
    input  logic        HRESP,
    input  logic [31:0] HRDATA,
    output logic [31:0] HADDR,
    output logic [31:0] HWDATA,
    output logic [1:0]  HSIZE,
    output logic [1:0]  HTRANS,
    output logic        HWRITE,
    output logic [31:0] dout_ext,
    output logic        bus_busy,
    output logic        bus_error
);
    localparam logic [1:0] HTRANS_IDLE   = 2'b00;
    localparam logic [1:0] HTRANS_NONSEQ = 2'b10;

    typedef enum logic [1:0] {
        ST_IDLE,
        ST_ADDR,
        ST_DATA
    } state_t;

    state_t state, next_state;

    logic [31:0] data_addr_q;
    logic [31:0] data_wdata_q;
    logic [2:0]  data_ls_ctrl_q;
    logic        data_write_q;
    logic        data_ifetch_q;
    logic [31:0] rdata_q;
    logic        error_q;

    logic        req_valid;
    logic        req_write;
    logic [1:0]  req_size;
    logic [31:0] req_wdata;

    assign req_valid = (mem_rs | mem_ws | ifetch) && !mem_addr[IO_SEL_BIT];
    assign req_write = mem_ws;
    assign req_size  = ifetch ? 2'b10 : load_store_ctrl[1:0];


    always_comb begin
        case (req_size)
            2'b00: begin
                case (mem_addr[1:0])
                    2'b00:   req_wdata = {24'b0, din[7:0]};
                    2'b01:   req_wdata = {16'b0, din[7:0], 8'b0};
                    2'b10:   req_wdata = {8'b0, din[7:0], 16'b0};
                    default: req_wdata = {din[7:0], 24'b0};
                endcase
            end
            2'b01:   req_wdata = mem_addr[1] ? {din[15:0], 16'b0} : {16'b0, din[15:0]};
            default: req_wdata = din;
        endcase
    end

    always_comb begin
        next_state = state;
        unique case (state)
            ST_IDLE: begin
                if (req_valid && HREADY) begin
                    next_state = ST_ADDR;
                end
            end
            ST_ADDR: begin
                if (HREADY) begin
                    next_state = ST_DATA;
                end
            end
            ST_DATA: begin
                if (HREADY) begin
                    // Allow back-to-back single transfer if a new request is ready
                    if (req_valid) next_state = ST_ADDR;
                    else next_state = ST_IDLE;
                end
            end
            default: next_state = ST_IDLE;
        endcase
    end

    // Bus control outputs (address phase)
    always_comb begin
        HADDR  = 32'h0;
        HWDATA = 32'h0;
        HSIZE  = 2'b00;
        HTRANS = HTRANS_IDLE;
        HWRITE = 1'b0;

        if (state == ST_ADDR) begin
            HADDR  = data_addr_q;
            HWRITE = data_write_q;
            HSIZE  = data_ifetch_q ? 2'b10 : data_ls_ctrl_q[1:0];
            HTRANS = HTRANS_NONSEQ;
        end else if (state == ST_DATA && data_write_q) begin
            HWDATA = data_wdata_q;
        end
    end

    assign bus_busy  = (state != ST_IDLE);
    assign bus_error = error_q;

    // Sequential state and pipeline registers
    always_ff @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            state          <= ST_IDLE;
            data_addr_q    <= 32'h0;
            data_wdata_q   <= 32'h0;
            data_ls_ctrl_q <= 3'b0;
            data_write_q   <= 1'b0;
            data_ifetch_q  <= 1'b0;
            rdata_q        <= 32'h0;
            error_q        <= 1'b0;
        end else begin
            state <= next_state;

            // Capture request when starting an address phase
            if ((state == ST_IDLE || (state == ST_DATA && HREADY)) && req_valid && HREADY) begin
                data_addr_q    <= mem_addr;
                data_wdata_q   <= req_wdata;
                data_ls_ctrl_q <= load_store_ctrl;
                data_write_q   <= req_write;
                data_ifetch_q  <= ifetch;
            end

            // Capture read data and response at end of data phase
            if (state == ST_DATA && HREADY) begin
                if (!data_write_q) begin
                    rdata_q <= HRDATA;
                end
                error_q <= HRESP;
            end
        end
    end

    // Read bypass
    logic [31:0] read_word;
    assign read_word = (state == ST_DATA && !data_write_q) ? HRDATA : rdata_q;


    logic [15:0] load_halfword;
    logic [7:0]  load_byte;
    logic        mem_byteaccess;
    logic        mem_halfwordaccess;
    logic        load_sign;
    logic [31:0] load_data;

    always_comb begin
        load_halfword      = data_addr_q[1] ? read_word[31:16] : read_word[15:0];
        load_byte          = data_addr_q[0] ? load_halfword[15:8] : load_halfword[7:0];
        mem_byteaccess     = (data_ls_ctrl_q[1:0] == 2'b00);
        mem_halfwordaccess = (data_ls_ctrl_q[1:0] == 2'b01);
        load_sign          = !data_ls_ctrl_q[2] &&
                             (mem_byteaccess ? load_byte[7] : load_halfword[15]);

        if (mem_byteaccess) begin
            load_data = {{24{load_sign}}, load_byte};
        end else if (mem_halfwordaccess) begin
            load_data = {{16{load_sign}}, load_halfword};
        end else begin
            load_data = read_word;
        end
    end

    assign dout_ext = data_ifetch_q ? read_word : load_data;
endmodule : ahb_test


module ahb_sram #(
    // Depth of the SRAM in 32-bit words
    parameter RAM_WORDS = 2048
) (
    input  wire        HCLK,
    input  wire        HRESETn,
    output wire        HREADY,
    output wire        HRESP,
    output reg  [31:0] HRDATA,
    input  wire [31:0] HADDR,
    input  wire [31:0] HWDATA,
    input  wire [1:0]  HSIZE,
    input  wire [1:0]  HTRANS,
    input  wire        HWRITE
);
    localparam int ADDR_W = $clog2(RAM_WORDS);

    (* ramstyle = "M9K" *) logic [31:0] ram [0:RAM_WORDS-1];

    initial begin
        $readmemh("fw.bin", ram);
    end

    assign HRESP = 1'b0; // OKAY only

    function automatic logic [3:0] make_wmask(
        input logic [1:0] size,
        input logic [1:0] low_addr
    );
        unique case (size)
            2'b00: begin // Byte
                unique case (low_addr)
                    2'b00:   make_wmask = 4'b0001;
                    2'b01:   make_wmask = 4'b0010;
                    2'b10:   make_wmask = 4'b0100;
                    default: make_wmask = 4'b1000;
                endcase
            end
            2'b01:   make_wmask = low_addr[1] ? 4'b1100 : 4'b0011; // Halfword
            default: make_wmask = 4'b1111; // Word
        endcase
    endfunction


    logic [ADDR_W-1:0] addr_q;
    logic [3:0]        wmask_q;
    logic              wr_data_phase_q;

    wire transfer_valid = HREADY && HTRANS[1];
    assign HREADY = !wr_data_phase_q;


    always_ff @(posedge HCLK) begin
        if (!HRESETn) begin
            addr_q          <= '0;
            wmask_q         <= 4'b0000;
            wr_data_phase_q <= 1'b0;
        end else begin
            wr_data_phase_q <= 1'b0;
            if (transfer_valid) begin
                addr_q <= HADDR[ADDR_W+1:2];
                if (HWRITE) begin
                    wmask_q         <= make_wmask(HSIZE, HADDR[1:0]);
                    wr_data_phase_q <= 1'b1;
                end
            end
        end
    end


    genvar b;
    generate
        for (b = 0; b < 4; b++) begin : gen_byte_lanes
            always_ff @(posedge HCLK) begin
                if (wr_data_phase_q && wmask_q[b]) begin
                    ram[addr_q][8*b +: 8] <= HWDATA[8*b +: 8];
                end
            end
        end
    endgenerate


    always_ff @(posedge HCLK) begin
        if (transfer_valid && !HWRITE) begin
            HRDATA <= ram[HADDR[ADDR_W+1:2]];
        end
    end

endmodule : ahb_sram



module w32 #(
	// Depth of the SRAM in 32-bit words (default 2048 = 8 KiB)
	parameter RAM_WORDS = 2048,
	// Address bit that selects IO instead of RAM; defaults to the first bit
	// above the RAM range so RAM and IO never overlap.
	parameter IO_SEL_BIT = $clog2(RAM_WORDS) + 2
) (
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
	wire io = mem_addr[IO_SEL_BIT];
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
	wire [1:0] pc_src;
	wire muldiv_en;
	wire muldiv_clr;
	wire muldiv_ready;
	wire muldiv_is_div;
	wire muldiv_en_mul;
	wire muldiv_en_div;
	wire [31:0] mul_out;
	wire [31:0] div_out;
	wire mul_ready;
	wire div_ready;

	// CSR / trap signals
	wire [11:0] csr_addr = instr[31:20];
	wire [2:0]  csr_funct3 = instr[14:12];
	wire [31:0] csr_rdata;
	wire [31:0] csr_wdata;
	wire [31:0] csr_operand;
	wire        csr_illegal;
	wire        csr_we;
	wire        csr_rd_sel;
	wire        trap;
	wire [4:0]  trap_cause;
	wire        mret;
	wire [31:0] trap_pc;
	wire [31:0] mret_pc;
	wire [31:0] trap_tval;
	wire [31:0] rd_final;
	wire [31:0] pc_in_mux;

	assign csr_operand = csr_funct3[2] ? {27'b0, instr[19:15]} : rs1;
	assign csr_wdata = (csr_funct3[1:0] == 2'b01) ? csr_operand :
	                   (csr_funct3[1:0] == 2'b10) ? (csr_rdata | csr_operand) :
	                                                (csr_rdata & ~csr_operand);
	assign trap_tval = (trap_cause == 5'd2) ? instr : 32'b0;
	assign rd_final = csr_rd_sel ? csr_rdata : rd;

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
		.HREADY(HREADY_m),
		.csr_illegal(csr_illegal),
		.csr_we(csr_we),
		.csr_rd_sel(csr_rd_sel),
		.trap(trap),
		.trap_cause(trap_cause),
		.mret(mret)
	);

	csr csr1 (
		.clk(clk),
		.reset(reset),
		.csr_addr(csr_addr),
		.csr_we(csr_we),
		.csr_wdata(csr_wdata),
		.csr_rdata(csr_rdata),
		.csr_illegal(csr_illegal),
		.trap(trap),
		.trap_cause(trap_cause),
		.trap_tval(trap_tval),
		.trap_epc(pc_out),
		.mret(mret),
		.mtvec_out(trap_pc),
		.mepc_out(mret_pc)
	);

	// funct3[2] distinguishes the multiply (000-011) and divide (100-111) groups
	assign muldiv_is_div = instr[14];
	assign muldiv_en_mul = muldiv_en & ~muldiv_is_div;
	assign muldiv_en_div = muldiv_en &  muldiv_is_div;

	mul_in muldiv1 (
	.clk(clk),
	.en(muldiv_en_mul),
	.clr(muldiv_clr),
	.funct3(instr[14:12]),
	.rs1(rs1),
	.rs2(rs2),
	.out(mul_out),
	.ready(mul_ready)
	);

	div_in div1 (
	.clk(clk),
	.en(muldiv_en_div),
	.clr(muldiv_clr),
	.funct3(instr[14:12]),
	.rs1(rs1),
	.rs2(rs2),
	.out(div_out),
	.ready(div_ready)
	);

	assign muldiv_out = muldiv_is_div ? div_out : mul_out;
	assign muldiv_ready = muldiv_is_div ? div_ready : mul_ready;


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


ahb_test #(
		.IO_SEL_BIT(IO_SEL_BIT)
) a1(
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

ahb_sram #(
	.RAM_WORDS(RAM_WORDS)
) a2(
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
		.in_1(alu_out),
		.in_2(mdrin),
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
		.rd(rd_final),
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

	mux_2b pc_mux1 (
		.sel(pc_src),
		.in_1(pc_plus_4),
		.in_2(alu_out_buf),
		.in_3(alu_out),
		.in_4({alu_out[31:1], 1'b0}),
		.out(pc_in_mux)
	);

	assign pc_in = trap ? trap_pc : (mret ? mret_pc : pc_in_mux);

endmodule
