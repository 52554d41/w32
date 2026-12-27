//   Following CSRs available:
//   mstatus  (0x300)  MIE/MPIE writable, MPP hardwired to 3 (M-only)
//   mie      (0x304)  read-only 0
//   mtvec    (0x305)  base[31:2] writable, direct mode only (MODE=0)
//   mscratch (0x340)  read/write
//   mepc     (0x341)  base[31:2] writable
//   mcause   (0x342)  read/write
//   mtval    (0x343)  read/write
//   mip      (0x344)  read-only 0

module csr (
	input  wire        clk,
	input  wire        reset,
	input  wire [11:0] csr_addr,
	input  wire        csr_we,
	input  wire [31:0] csr_wdata,
	output reg  [31:0] csr_rdata,
	output reg         csr_illegal,
	input  wire        trap,
	input  wire [4:0]  trap_cause,
	input  wire [31:0] trap_tval,
	input  wire [31:0] trap_epc,
	input  wire        mret,
	output wire [31:0] mtvec_out,
	output wire [31:0] mepc_out
);

	localparam [11:0] CSR_MSTATUS  = 12'h300;
	localparam [11:0] CSR_MIE      = 12'h304;
	localparam [11:0] CSR_MTVEC    = 12'h305;
	localparam [11:0] CSR_MSCRATCH = 12'h340;
	localparam [11:0] CSR_MEPC     = 12'h341;
	localparam [11:0] CSR_MCAUSE   = 12'h342;
	localparam [11:0] CSR_MTVAL    = 12'h343;
	localparam [11:0] CSR_MIP      = 12'h344;

	reg        mie_q;     // mstatus.MIE  (bit 3)
	reg        mpie_q;    // mstatus.MPIE (bit 7)
	reg [31:0] mtvec_q;
	reg [31:0] mepc_q;
	reg [31:0] mcause_q;
	reg [31:0] mtval_q;
	reg [31:0] mscratch_q;

	wire [31:0] mstatus_rd = {19'b0, 2'b11, 3'b0, mpie_q, 3'b0, mie_q, 3'b0};

	assign mtvec_out = {mtvec_q[31:2], 2'b00};
	assign mepc_out  = {mepc_q[31:2], 2'b00};

	always @(*) begin
		csr_illegal = 1'b0;
		csr_rdata   = 32'b0;
		case (csr_addr)
			CSR_MSTATUS:  csr_rdata = mstatus_rd;
			CSR_MIE:      csr_rdata = 32'b0;
			CSR_MTVEC:    csr_rdata = {mtvec_q[31:2], 2'b00};
			CSR_MSCRATCH: csr_rdata = mscratch_q;
			CSR_MEPC:     csr_rdata = {mepc_q[31:2], 2'b00};
			CSR_MCAUSE:   csr_rdata = mcause_q;
			CSR_MTVAL:    csr_rdata = mtval_q;
			CSR_MIP:      csr_rdata = 32'b0;
			12'hF11, 12'hF12, 12'hF13, 12'hF14, 12'hF15: begin
				csr_rdata = 32'b0;
			end
			default: begin
				if (((csr_addr >= 12'h323) && (csr_addr <= 12'h33F)) ||
				    ((csr_addr >= 12'hB03) && (csr_addr <= 12'hB1F))) begin
					csr_rdata = 32'b0;
				end else begin
					csr_rdata   = 32'b0;
					csr_illegal = 1'b1;
				end
			end
		endcase
	end

	always @(posedge clk) begin
		if (reset) begin
			mie_q      <= 1'b0;
			mpie_q     <= 1'b0;
			mtvec_q    <= 32'b0;
			mepc_q     <= 32'b0;
			mcause_q   <= 32'b0;
			mtval_q    <= 32'b0;
			mscratch_q <= 32'b0;
		end else if (trap) begin
			mepc_q   <= {trap_epc[31:2], 2'b00};
			mcause_q <= {27'b0, trap_cause};
			mtval_q  <= trap_tval;
			mpie_q   <= mie_q;
			mie_q    <= 1'b0;
		end else if (mret) begin
			mie_q    <= mpie_q;
			mpie_q   <= 1'b1;
		end else if (csr_we) begin
			case (csr_addr)
				CSR_MSTATUS: begin
					mie_q  <= csr_wdata[3];
					mpie_q <= csr_wdata[7];
				end
				CSR_MTVEC:    mtvec_q    <= {csr_wdata[31:2], 2'b00};
				CSR_MSCRATCH: mscratch_q <= csr_wdata;
				CSR_MEPC:     mepc_q     <= {csr_wdata[31:2], 2'b00};
				CSR_MCAUSE:   mcause_q   <= csr_wdata;
				CSR_MTVAL:    mtval_q    <= csr_wdata;
				default: ;
			endcase
		end
	end

endmodule
