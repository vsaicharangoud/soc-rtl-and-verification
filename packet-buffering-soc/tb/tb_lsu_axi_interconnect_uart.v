`timescale 1ns/1ps
`default_nettype none

/*
 * ================================================================
 * LSU AXI Master -> AXI 3x8 -> UART integration testbench
 *
 * Path under test:
 *
 *   LSU AXI test master
 *   (axi_master_project.v)
 *          |
 *          | AXI4
 *          v
 *   axi_interconnect_wrap_3x8
 *          |
 *          | M02
 *          v
 *   axi4_to_axi4lite_uart_adapter
 *          |
 *          | AXI-Lite-style
 *          v
 *      axi_uart_top
 *
 * S00 of the 3x8 interconnect represents the LSU AXI master.
 * S01/S02 are intentionally idle in this bring-up test.
 *
 * UART register map:
 *   0x00 : THR/RBR
 *   0x04 : IER
 *   0x08 : BAUD DIVISOR
 *   0x0C : LCR
 *   0x14 : LSR
 *
 * UART base address:
 *   0x0002_0000
 * ================================================================
 */

module tb_lsu_axi_interconnect_uart;

    localparam DATA_WIDTH = 32;
    localparam ADDR_WIDTH = 32;
    localparam STRB_WIDTH = 4;
    localparam ID_WIDTH   = 8;

    reg clk = 1'b0;
    reg rst = 1'b1;

    always #5 clk = ~clk;       // 100 MHz

    /* ============================================================
     * MASTER LOCAL COMMAND INTERFACE
     * ============================================================ */
    reg                  cmd_valid;
    wire                 cmd_ready;
    wire                 master_busy;
    reg                  cmd_write;
    reg  [31:0]          cmd_addr;
    reg  [31:0]          cmd_wdata;
    reg  [3:0]           cmd_wstrb;
    reg  [2:0]           cmd_prot;
    reg  [3:0]           cmd_cache;
    reg  [3:0]           cmd_qos;

    wire                 master_done;
    wire                 master_error;
    wire [1:0]           master_resp;
    wire [31:0]          master_read_data;

    /* ============================================================
     * MASTER AXI SIGNALS
     * ============================================================ */
    wire [7:0]  mst_awid;
    wire [31:0] mst_awaddr;
    wire [7:0]  mst_awlen;
    wire [2:0]  mst_awsize;
    wire [1:0]  mst_awburst;
    wire        mst_awlock;
    wire [3:0]  mst_awcache;
    wire [2:0]  mst_awprot;
    wire [3:0]  mst_awqos;
    wire [3:0]  mst_awregion;
    wire        mst_awvalid;
    wire        mst_awready;

    wire [31:0] mst_wdata;
    wire [3:0]  mst_wstrb;
    wire        mst_wlast;
    wire        mst_wvalid;
    wire        mst_wready;

    wire [7:0]  mst_bid;
    wire [1:0]  mst_bresp;
    wire        mst_bvalid;
    wire        mst_bready;

    wire [7:0]  mst_arid;
    wire [31:0] mst_araddr;
    wire [7:0]  mst_arlen;
    wire [2:0]  mst_arsize;
    wire [1:0]  mst_arburst;
    wire        mst_arlock;
    wire [3:0]  mst_arcache;
    wire [2:0]  mst_arprot;
    wire [3:0]  mst_arqos;
    wire [3:0]  mst_arregion;
    wire        mst_arvalid;
    wire        mst_arready;

    wire [7:0]  mst_rid;
    wire [31:0] mst_rdata;
    wire [1:0]  mst_rresp;
    wire        mst_rlast;
    wire        mst_rvalid;
    wire        mst_rready;

    /* ============================================================
     * 3x8 INTERCONNECT - S00/S01/S02
     * ============================================================ */

    /* S01/S02 are tied idle. Their output READY/response signals
       are intentionally left unconnected because no master drives
       these ports in this test. */

    /* ============================================================
     * M00-M07 interconnect-side signals
     *
     * For M00, M01, M03-M07 no peripheral is attached yet.
     * Their READY/VALID inputs are tied inactive.
     * M02 is connected to the UART adapter.
     * ============================================================ */

    /* -------- M00 -------- */
    wire [7:0]  m00_awid;
    wire [31:0] m00_awaddr;
    wire [7:0]  m00_awlen;
    wire [2:0]  m00_awsize;
    wire [1:0]  m00_awburst;
    wire        m00_awlock;
    wire [3:0]  m00_awcache;
    wire [2:0]  m00_awprot;
    wire [3:0]  m00_awqos;
    wire [3:0]  m00_awregion;
    wire        m00_awvalid;
    wire        m00_awready = 1'b0;
    wire [31:0] m00_wdata;
    wire [3:0]  m00_wstrb;
    wire        m00_wlast;
    wire        m00_wvalid;
    wire        m00_wready = 1'b0;
    wire [7:0]  m00_bid = 8'd0;
    wire [1:0]  m00_bresp = 2'b00;
    wire        m00_bvalid = 1'b0;
    wire        m00_bready;
    wire [7:0]  m00_arid;
    wire [31:0] m00_araddr;
    wire [7:0]  m00_arlen;
    wire [2:0]  m00_arsize;
    wire [1:0]  m00_arburst;
    wire        m00_arlock;
    wire [3:0]  m00_arcache;
    wire [2:0]  m00_arprot;
    wire [3:0]  m00_arqos;
    wire [3:0]  m00_arregion;
    wire        m00_arvalid;
    wire        m00_arready = 1'b0;
    wire [7:0]  m00_rid = 8'd0;
    wire [31:0] m00_rdata = 32'd0;
    wire [1:0]  m00_rresp = 2'b00;
    wire        m00_rlast = 1'b0;
    wire        m00_rvalid = 1'b0;
    wire        m00_rready;

    /* -------- M01 -------- */
    wire [7:0]  m01_awid;
    wire [31:0] m01_awaddr;
    wire [7:0]  m01_awlen;
    wire [2:0]  m01_awsize;
    wire [1:0]  m01_awburst;
    wire        m01_awlock;
    wire [3:0]  m01_awcache;
    wire [2:0]  m01_awprot;
    wire [3:0]  m01_awqos;
    wire [3:0]  m01_awregion;
    wire        m01_awvalid;
    wire        m01_awready = 1'b0;
    wire [31:0] m01_wdata;
    wire [3:0]  m01_wstrb;
    wire        m01_wlast;
    wire        m01_wvalid;
    wire        m01_wready = 1'b0;
    wire [7:0]  m01_bid = 8'd0;
    wire [1:0]  m01_bresp = 2'b00;
    wire        m01_bvalid = 1'b0;
    wire        m01_bready;
    wire [7:0]  m01_arid;
    wire [31:0] m01_araddr;
    wire [7:0]  m01_arlen;
    wire [2:0]  m01_arsize;
    wire [1:0]  m01_arburst;
    wire        m01_arlock;
    wire [3:0]  m01_arcache;
    wire [2:0]  m01_arprot;
    wire [3:0]  m01_arqos;
    wire [3:0]  m01_arregion;
    wire        m01_arvalid;
    wire        m01_arready = 1'b0;
    wire [7:0]  m01_rid = 8'd0;
    wire [31:0] m01_rdata = 32'd0;
    wire [1:0]  m01_rresp = 2'b00;
    wire        m01_rlast = 1'b0;
    wire        m01_rvalid = 1'b0;
    wire        m01_rready;

    /* -------- M02 : UART -------- */
    wire [7:0]  m02_awid;
    wire [31:0] m02_awaddr;
    wire [7:0]  m02_awlen;
    wire [2:0]  m02_awsize;
    wire [1:0]  m02_awburst;
    wire        m02_awlock;
    wire [3:0]  m02_awcache;
    wire [2:0]  m02_awprot;
    wire [3:0]  m02_awqos;
    wire [3:0]  m02_awregion;
    wire        m02_awvalid;
    wire        m02_awready;
    wire [31:0] m02_wdata;
    wire [3:0]  m02_wstrb;
    wire        m02_wlast;
    wire        m02_wvalid;
    wire        m02_wready;
    wire [7:0]  m02_bid;
    wire [1:0]  m02_bresp;
    wire        m02_bvalid;
    wire        m02_bready;
    wire [7:0]  m02_arid;
    wire [31:0] m02_araddr;
    wire [7:0]  m02_arlen;
    wire [2:0]  m02_arsize;
    wire [1:0]  m02_arburst;
    wire        m02_arlock;
    wire [3:0]  m02_arcache;
    wire [2:0]  m02_arprot;
    wire [3:0]  m02_arqos;
    wire [3:0]  m02_arregion;
    wire        m02_arvalid;
    wire        m02_arready;
    wire [7:0]  m02_rid;
    wire [31:0] m02_rdata;
    wire [1:0]  m02_rresp;
    wire        m02_rlast;
    wire        m02_rvalid;
    wire        m02_rready;

    /* -------- M03-M07 -------- */
    wire [7:0]  m03_awid; wire [31:0] m03_awaddr; wire [7:0] m03_awlen;
    wire [2:0]  m03_awsize; wire [1:0] m03_awburst; wire m03_awlock;
    wire [3:0] m03_awcache; wire [2:0] m03_awprot; wire [3:0] m03_awqos;
    wire [3:0] m03_awregion; wire m03_awvalid; wire m03_awready=1'b0;
    wire [31:0] m03_wdata; wire [3:0] m03_wstrb; wire m03_wlast;
    wire m03_wvalid; wire m03_wready=1'b0; wire [7:0] m03_bid=0;
    wire [1:0] m03_bresp=0; wire m03_bvalid=0; wire m03_bready;
    wire [7:0] m03_arid; wire [31:0] m03_araddr; wire [7:0] m03_arlen;
    wire [2:0] m03_arsize; wire [1:0] m03_arburst; wire m03_arlock;
    wire [3:0] m03_arcache; wire [2:0] m03_arprot; wire [3:0] m03_arqos;
    wire [3:0] m03_arregion; wire m03_arvalid; wire m03_arready=0;
    wire [7:0] m03_rid=0; wire [31:0] m03_rdata=0; wire [1:0] m03_rresp=0;
    wire m03_rlast=0; wire m03_rvalid=0; wire m03_rready;

    wire [7:0]  m04_awid; wire [31:0] m04_awaddr; wire [7:0] m04_awlen;
    wire [2:0]  m04_awsize; wire [1:0] m04_awburst; wire m04_awlock;
    wire [3:0]  m04_awcache; wire [2:0] m04_awprot; wire [3:0] m04_awqos;
    wire [3:0]  m04_awregion; wire m04_awvalid; wire m04_awready=0;
    wire [31:0] m04_wdata; wire [3:0] m04_wstrb; wire m04_wlast;
    wire m04_wvalid; wire m04_wready=0; wire [7:0] m04_bid=0; wire [1:0] m04_bresp=0;
    wire m04_bvalid=0; wire m04_bready; wire [7:0] m04_arid; wire [31:0] m04_araddr;
    wire [7:0] m04_arlen; wire [2:0] m04_arsize; wire [1:0] m04_arburst; wire m04_arlock;
    wire [3:0] m04_arcache; wire [2:0] m04_arprot; wire [3:0] m04_arqos; wire [3:0] m04_arregion;
    wire m04_arvalid; wire m04_arready=0; wire [7:0] m04_rid=0; wire [31:0] m04_rdata=0;
    wire [1:0] m04_rresp=0; wire m04_rlast=0; wire m04_rvalid=0; wire m04_rready;

    wire [7:0]  m05_awid; wire [31:0] m05_awaddr; wire [7:0] m05_awlen;
    wire [2:0]  m05_awsize; wire [1:0] m05_awburst; wire m05_awlock;
    wire [3:0]  m05_awcache; wire [2:0] m05_awprot; wire [3:0] m05_awqos; wire [3:0] m05_awregion;
    wire m05_awvalid; wire m05_awready=0; wire [31:0] m05_wdata; wire [3:0] m05_wstrb; wire m05_wlast;
    wire m05_wvalid; wire m05_wready=0; wire [7:0] m05_bid=0; wire [1:0] m05_bresp=0; wire m05_bvalid=0; wire m05_bready;
    wire [7:0] m05_arid; wire [31:0] m05_araddr; wire [7:0] m05_arlen; wire [2:0] m05_arsize; wire [1:0] m05_arburst;
    wire m05_arlock; wire [3:0] m05_arcache; wire [2:0] m05_arprot; wire [3:0] m05_arqos; wire [3:0] m05_arregion;
    wire m05_arvalid; wire m05_arready=0; wire [7:0] m05_rid=0; wire [31:0] m05_rdata=0; wire [1:0] m05_rresp=0;
    wire m05_rlast=0; wire m05_rvalid=0; wire m05_rready;

    wire [7:0]  m06_awid; wire [31:0] m06_awaddr; wire [7:0] m06_awlen;
    wire [2:0]  m06_awsize; wire [1:0] m06_awburst; wire m06_awlock; wire [3:0] m06_awcache; wire [2:0] m06_awprot;
    wire [3:0] m06_awqos; wire [3:0] m06_awregion; wire m06_awvalid; wire m06_awready=0; wire [31:0] m06_wdata;
    wire [3:0] m06_wstrb; wire m06_wlast; wire m06_wvalid; wire m06_wready=0; wire [7:0] m06_bid=0; wire [1:0] m06_bresp=0;
    wire m06_bvalid=0; wire m06_bready; wire [7:0] m06_arid; wire [31:0] m06_araddr; wire [7:0] m06_arlen;
    wire [2:0] m06_arsize; wire [1:0] m06_arburst; wire m06_arlock; wire [3:0] m06_arcache; wire [2:0] m06_arprot;
    wire [3:0] m06_arqos; wire [3:0] m06_arregion; wire m06_arvalid; wire m06_arready=0; wire [7:0] m06_rid=0;
    wire [31:0] m06_rdata=0; wire [1:0] m06_rresp=0; wire m06_rlast=0; wire m06_rvalid=0; wire m06_rready;

    wire [7:0]  m07_awid; wire [31:0] m07_awaddr; wire [7:0] m07_awlen;
    wire [2:0] m07_awsize; wire [1:0] m07_awburst; wire m07_awlock; wire [3:0] m07_awcache; wire [2:0] m07_awprot;
    wire [3:0] m07_awqos; wire [3:0] m07_awregion; wire m07_awvalid; wire m07_awready=0; wire [31:0] m07_wdata;
    wire [3:0] m07_wstrb; wire m07_wlast; wire m07_wvalid; wire m07_wready=0; wire [7:0] m07_bid=0; wire [1:0] m07_bresp=0;
    wire m07_bvalid=0; wire m07_bready; wire [7:0] m07_arid; wire [31:0] m07_araddr; wire [7:0] m07_arlen;
    wire [2:0] m07_arsize; wire [1:0] m07_arburst; wire m07_arlock; wire [3:0] m07_arcache; wire [2:0] m07_arprot;
    wire [3:0] m07_arqos; wire [3:0] m07_arregion; wire m07_arvalid; wire m07_arready=0; wire [7:0] m07_rid=0;
    wire [31:0] m07_rdata=0; wire [1:0] m07_rresp=0; wire m07_rlast=0; wire m07_rvalid=0; wire m07_rready;

    /* ============================================================
     * UART adapter side
     * ============================================================ */
    wire uart_awvalid_i, uart_awready_o;
    wire [11:0] uart_awid_i;
    wire [4:0]  uart_awaddr_i;
    wire uart_wvalid_i, uart_wready_o;
    wire [31:0] uart_wdata_i;
    wire [3:0]  uart_wstrb_i;
    wire [11:0] uart_bid_o;
    wire [1:0]  uart_bresp_o;
    wire uart_bvalid_o, uart_bready_i;

    wire uart_arvalid_i, uart_arready_o;
    wire [11:0] uart_arid_i;
    wire [4:0] uart_araddr_i;
    wire [11:0] uart_rid_o;
    wire [31:0] uart_rdata_o;
    wire [1:0] uart_rresp_o;
    wire uart_rvalid_o, uart_rready_i;

    wire uart_tx;
    wire uart_rx = 1'b1;
    wire uart_irq;

    /* ============================================================
     * MASTER
     * ============================================================ */
    // Temporary behavioral model of the RISC-V LSU AXI master
    axi_master_project #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .STRB_WIDTH(STRB_WIDTH),
        .ID_WIDTH(ID_WIDTH),
        .ID_VALUE(8'h5A)
    ) u_master (
        .clk(clk),
        .rst(rst),
        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),
        .busy(master_busy),
        .cmd_write(cmd_write),
        .cmd_addr(cmd_addr),
        .cmd_wdata(cmd_wdata),
        .cmd_wstrb(cmd_wstrb),
        .cmd_prot(cmd_prot),
        .cmd_cache(cmd_cache),
        .cmd_qos(cmd_qos),
        .done(master_done),
        .error(master_error),
        .resp(master_resp),
        .read_data(master_read_data),

        .m_axi_awid(mst_awid), .m_axi_awaddr(mst_awaddr), .m_axi_awlen(mst_awlen),
        .m_axi_awsize(mst_awsize), .m_axi_awburst(mst_awburst), .m_axi_awlock(mst_awlock),
        .m_axi_awcache(mst_awcache), .m_axi_awprot(mst_awprot), .m_axi_awqos(mst_awqos),
        .m_axi_awregion(mst_awregion), .m_axi_awuser(), .m_axi_awvalid(mst_awvalid),
        .m_axi_awready(mst_awready),

        .m_axi_wdata(mst_wdata), .m_axi_wstrb(mst_wstrb), .m_axi_wlast(mst_wlast),
        .m_axi_wuser(), .m_axi_wvalid(mst_wvalid), .m_axi_wready(mst_wready),

        .m_axi_bid(mst_bid), .m_axi_bresp(mst_bresp), .m_axi_buser(),
        .m_axi_bvalid(mst_bvalid), .m_axi_bready(mst_bready),

        .m_axi_arid(mst_arid), .m_axi_araddr(mst_araddr), .m_axi_arlen(mst_arlen),
        .m_axi_arsize(mst_arsize), .m_axi_arburst(mst_arburst), .m_axi_arlock(mst_arlock),
        .m_axi_arcache(mst_arcache), .m_axi_arprot(mst_arprot), .m_axi_arqos(mst_arqos),
        .m_axi_arregion(mst_arregion), .m_axi_aruser(), .m_axi_arvalid(mst_arvalid),
        .m_axi_arready(mst_arready),

        .m_axi_rid(mst_rid), .m_axi_rdata(mst_rdata), .m_axi_rresp(mst_rresp),
        .m_axi_rlast(mst_rlast), .m_axi_ruser(), .m_axi_rvalid(mst_rvalid),
        .m_axi_rready(mst_rready)
    );

    /* ============================================================
     * 3x8 INTERCONNECT
     * ============================================================ */
    axi_interconnect_wrap_3x8 u_interconnect (
        .clk(clk),
        .rst(rst),

        /* S00 = test AXI master */
        .s00_axi_awid(mst_awid), .s00_axi_awaddr(mst_awaddr), .s00_axi_awlen(mst_awlen),
        .s00_axi_awsize(mst_awsize), .s00_axi_awburst(mst_awburst), .s00_axi_awlock(mst_awlock),
        .s00_axi_awcache(mst_awcache), .s00_axi_awprot(mst_awprot), .s00_axi_awqos(mst_awqos),
        .s00_axi_awuser(1'b0), .s00_axi_awvalid(mst_awvalid), .s00_axi_awready(mst_awready),
        .s00_axi_wdata(mst_wdata), .s00_axi_wstrb(mst_wstrb), .s00_axi_wlast(mst_wlast),
        .s00_axi_wuser(1'b0), .s00_axi_wvalid(mst_wvalid), .s00_axi_wready(mst_wready),
        .s00_axi_bid(mst_bid), .s00_axi_bresp(mst_bresp), .s00_axi_buser(),
        .s00_axi_bvalid(mst_bvalid), .s00_axi_bready(mst_bready),
        .s00_axi_arid(mst_arid), .s00_axi_araddr(mst_araddr), .s00_axi_arlen(mst_arlen),
        .s00_axi_arsize(mst_arsize), .s00_axi_arburst(mst_arburst), .s00_axi_arlock(mst_arlock),
        .s00_axi_arcache(mst_arcache), .s00_axi_arprot(mst_arprot), .s00_axi_arqos(mst_arqos),
        .s00_axi_aruser(1'b0), .s00_axi_arvalid(mst_arvalid), .s00_axi_arready(mst_arready),
        .s00_axi_rid(mst_rid), .s00_axi_rdata(mst_rdata), .s00_axi_rresp(mst_rresp),
        .s00_axi_rlast(mst_rlast), .s00_axi_ruser(), .s00_axi_rvalid(mst_rvalid),
        .s00_axi_rready(mst_rready),

        /* S01 idle */
        .s01_axi_awid(8'd0), .s01_axi_awaddr(32'd0), .s01_axi_awlen(8'd0),
        .s01_axi_awsize(3'd0), .s01_axi_awburst(2'd0), .s01_axi_awlock(1'b0),
        .s01_axi_awcache(4'd0), .s01_axi_awprot(3'd0), .s01_axi_awqos(4'd0),
        .s01_axi_awuser(1'b0), .s01_axi_awvalid(1'b0), .s01_axi_awready(),
        .s01_axi_wdata(32'd0), .s01_axi_wstrb(4'd0), .s01_axi_wlast(1'b0),
        .s01_axi_wuser(1'b0), .s01_axi_wvalid(1'b0), .s01_axi_wready(),
        .s01_axi_bid(), .s01_axi_bresp(), .s01_axi_buser(), .s01_axi_bvalid(), .s01_axi_bready(1'b0),
        .s01_axi_arid(8'd0), .s01_axi_araddr(32'd0), .s01_axi_arlen(8'd0),
        .s01_axi_arsize(3'd0), .s01_axi_arburst(2'd0), .s01_axi_arlock(1'b0),
        .s01_axi_arcache(4'd0), .s01_axi_arprot(3'd0), .s01_axi_arqos(4'd0),
        .s01_axi_aruser(1'b0), .s01_axi_arvalid(1'b0), .s01_axi_arready(),
        .s01_axi_rid(), .s01_axi_rdata(), .s01_axi_rresp(), .s01_axi_rlast(),
        .s01_axi_ruser(), .s01_axi_rvalid(), .s01_axi_rready(1'b0),

        /* S02 idle */
        .s02_axi_awid(8'd0), .s02_axi_awaddr(32'd0), .s02_axi_awlen(8'd0),
        .s02_axi_awsize(3'd0), .s02_axi_awburst(2'd0), .s02_axi_awlock(1'b0),
        .s02_axi_awcache(4'd0), .s02_axi_awprot(3'd0), .s02_axi_awqos(4'd0),
        .s02_axi_awuser(1'b0), .s02_axi_awvalid(1'b0), .s02_axi_awready(),
        .s02_axi_wdata(32'd0), .s02_axi_wstrb(4'd0), .s02_axi_wlast(1'b0),
        .s02_axi_wuser(1'b0), .s02_axi_wvalid(1'b0), .s02_axi_wready(),
        .s02_axi_bid(), .s02_axi_bresp(), .s02_axi_buser(), .s02_axi_bvalid(), .s02_axi_bready(1'b0),
        .s02_axi_arid(8'd0), .s02_axi_araddr(32'd0), .s02_axi_arlen(8'd0),
        .s02_axi_arsize(3'd0), .s02_axi_arburst(2'd0), .s02_axi_arlock(1'b0),
        .s02_axi_arcache(4'd0), .s02_axi_arprot(3'd0), .s02_axi_arqos(4'd0),
        .s02_axi_aruser(1'b0), .s02_axi_arvalid(1'b0), .s02_axi_arready(),
        .s02_axi_rid(), .s02_axi_rdata(), .s02_axi_rresp(), .s02_axi_rlast(),
        .s02_axi_ruser(), .s02_axi_rvalid(), .s02_axi_rready(1'b0),

        /* M00 */
        .m00_axi_awid(m00_awid), .m00_axi_awaddr(m00_awaddr), .m00_axi_awlen(m00_awlen),
        .m00_axi_awsize(m00_awsize), .m00_axi_awburst(m00_awburst), .m00_axi_awlock(m00_awlock),
        .m00_axi_awcache(m00_awcache), .m00_axi_awprot(m00_awprot), .m00_axi_awqos(m00_awqos),
        .m00_axi_awregion(m00_awregion), .m00_axi_awuser(), .m00_axi_awvalid(m00_awvalid), .m00_axi_awready(m00_awready),
        .m00_axi_wdata(m00_wdata), .m00_axi_wstrb(m00_wstrb), .m00_axi_wlast(m00_wlast), .m00_axi_wuser(),
        .m00_axi_wvalid(m00_wvalid), .m00_axi_wready(m00_wready), .m00_axi_bid(m00_bid), .m00_axi_bresp(m00_bresp),
        .m00_axi_buser(), .m00_axi_bvalid(m00_bvalid), .m00_axi_bready(m00_bready),
        .m00_axi_arid(m00_arid), .m00_axi_araddr(m00_araddr), .m00_axi_arlen(m00_arlen), .m00_axi_arsize(m00_arsize),
        .m00_axi_arburst(m00_arburst), .m00_axi_arlock(m00_arlock), .m00_axi_arcache(m00_arcache), .m00_axi_arprot(m00_arprot),
        .m00_axi_arqos(m00_arqos), .m00_axi_arregion(m00_arregion), .m00_axi_aruser(), .m00_axi_arvalid(m00_arvalid),
        .m00_axi_arready(m00_arready), .m00_axi_rid(m00_rid), .m00_axi_rdata(m00_rdata), .m00_axi_rresp(m00_rresp),
        .m00_axi_rlast(m00_rlast), .m00_axi_ruser(), .m00_axi_rvalid(m00_rvalid), .m00_axi_rready(m00_rready),

        /* M01 */
        .m01_axi_awid(m01_awid), .m01_axi_awaddr(m01_awaddr), .m01_axi_awlen(m01_awlen),
        .m01_axi_awsize(m01_awsize), .m01_axi_awburst(m01_awburst), .m01_axi_awlock(m01_awlock),
        .m01_axi_awcache(m01_awcache), .m01_axi_awprot(m01_awprot), .m01_axi_awqos(m01_awqos), .m01_axi_awregion(m01_awregion),
        .m01_axi_awuser(), .m01_axi_awvalid(m01_awvalid), .m01_axi_awready(m01_awready),
        .m01_axi_wdata(m01_wdata), .m01_axi_wstrb(m01_wstrb), .m01_axi_wlast(m01_wlast), .m01_axi_wuser(),
        .m01_axi_wvalid(m01_wvalid), .m01_axi_wready(m01_wready), .m01_axi_bid(m01_bid), .m01_axi_bresp(m01_bresp),
        .m01_axi_buser(), .m01_axi_bvalid(m01_bvalid), .m01_axi_bready(m01_bready), .m01_axi_arid(m01_arid),
        .m01_axi_araddr(m01_araddr), .m01_axi_arlen(m01_arlen), .m01_axi_arsize(m01_arsize), .m01_axi_arburst(m01_arburst),
        .m01_axi_arlock(m01_arlock), .m01_axi_arcache(m01_arcache), .m01_axi_arprot(m01_arprot), .m01_axi_arqos(m01_arqos),
        .m01_axi_arregion(m01_arregion), .m01_axi_aruser(), .m01_axi_arvalid(m01_arvalid), .m01_axi_arready(m01_arready),
        .m01_axi_rid(m01_rid), .m01_axi_rdata(m01_rdata), .m01_axi_rresp(m01_rresp), .m01_axi_rlast(m01_rlast),
        .m01_axi_ruser(), .m01_axi_rvalid(m01_rvalid), .m01_axi_rready(m01_rready),

        /* M02 UART */
        .m02_axi_awid(m02_awid), .m02_axi_awaddr(m02_awaddr), .m02_axi_awlen(m02_awlen),
        .m02_axi_awsize(m02_awsize), .m02_axi_awburst(m02_awburst), .m02_axi_awlock(m02_awlock),
        .m02_axi_awcache(m02_awcache), .m02_axi_awprot(m02_awprot), .m02_axi_awqos(m02_awqos), .m02_axi_awregion(m02_awregion),
        .m02_axi_awuser(), .m02_axi_awvalid(m02_awvalid), .m02_axi_awready(m02_awready),
        .m02_axi_wdata(m02_wdata), .m02_axi_wstrb(m02_wstrb), .m02_axi_wlast(m02_wlast), .m02_axi_wuser(),
        .m02_axi_wvalid(m02_wvalid), .m02_axi_wready(m02_wready), .m02_axi_bid(m02_bid), .m02_axi_bresp(m02_bresp),
        .m02_axi_buser(), .m02_axi_bvalid(m02_bvalid), .m02_axi_bready(m02_bready), .m02_axi_arid(m02_arid),
        .m02_axi_araddr(m02_araddr), .m02_axi_arlen(m02_arlen), .m02_axi_arsize(m02_arsize), .m02_axi_arburst(m02_arburst),
        .m02_axi_arlock(m02_arlock), .m02_axi_arcache(m02_arcache), .m02_axi_arprot(m02_arprot), .m02_axi_arqos(m02_arqos),
        .m02_axi_arregion(m02_arregion), .m02_axi_aruser(), .m02_axi_arvalid(m02_arvalid), .m02_axi_arready(m02_arready),
        .m02_axi_rid(m02_rid), .m02_axi_rdata(m02_rdata), .m02_axi_rresp(m02_rresp), .m02_axi_rlast(m02_rlast),
        .m02_axi_ruser(), .m02_axi_rvalid(m02_rvalid), .m02_axi_rready(m02_rready),

        /* M03 */
        .m03_axi_awid(m03_awid), .m03_axi_awaddr(m03_awaddr), .m03_axi_awlen(m03_awlen), .m03_axi_awsize(m03_awsize), .m03_axi_awburst(m03_awburst),
        .m03_axi_awlock(m03_awlock), .m03_axi_awcache(m03_awcache), .m03_axi_awprot(m03_awprot), .m03_axi_awqos(m03_awqos), .m03_axi_awregion(m03_awregion),
        .m03_axi_awuser(), .m03_axi_awvalid(m03_awvalid), .m03_axi_awready(m03_awready), .m03_axi_wdata(m03_wdata), .m03_axi_wstrb(m03_wstrb),
        .m03_axi_wlast(m03_wlast), .m03_axi_wuser(), .m03_axi_wvalid(m03_wvalid), .m03_axi_wready(m03_wready), .m03_axi_bid(m03_bid), .m03_axi_bresp(m03_bresp),
        .m03_axi_buser(), .m03_axi_bvalid(m03_bvalid), .m03_axi_bready(m03_bready), .m03_axi_arid(m03_arid), .m03_axi_araddr(m03_araddr), .m03_axi_arlen(m03_arlen),
        .m03_axi_arsize(m03_arsize), .m03_axi_arburst(m03_arburst), .m03_axi_arlock(m03_arlock), .m03_axi_arcache(m03_arcache), .m03_axi_arprot(m03_arprot),
        .m03_axi_arqos(m03_arqos), .m03_axi_arregion(m03_arregion), .m03_axi_aruser(), .m03_axi_arvalid(m03_arvalid), .m03_axi_arready(m03_arready),
        .m03_axi_rid(m03_rid), .m03_axi_rdata(m03_rdata), .m03_axi_rresp(m03_rresp), .m03_axi_rlast(m03_rlast), .m03_axi_ruser(), .m03_axi_rvalid(m03_rvalid), .m03_axi_rready(m03_rready),

        /* M04 */
        .m04_axi_awid(m04_awid), .m04_axi_awaddr(m04_awaddr), .m04_axi_awlen(m04_awlen), .m04_axi_awsize(m04_awsize), .m04_axi_awburst(m04_awburst),
        .m04_axi_awlock(m04_awlock), .m04_axi_awcache(m04_awcache), .m04_axi_awprot(m04_awprot), .m04_axi_awqos(m04_awqos), .m04_axi_awregion(m04_awregion),
        .m04_axi_awuser(), .m04_axi_awvalid(m04_awvalid), .m04_axi_awready(m04_awready), .m04_axi_wdata(m04_wdata), .m04_axi_wstrb(m04_wstrb),
        .m04_axi_wlast(m04_wlast), .m04_axi_wuser(), .m04_axi_wvalid(m04_wvalid), .m04_axi_wready(m04_wready), .m04_axi_bid(m04_bid), .m04_axi_bresp(m04_bresp),
        .m04_axi_buser(), .m04_axi_bvalid(m04_bvalid), .m04_axi_bready(m04_bready), .m04_axi_arid(m04_arid), .m04_axi_araddr(m04_araddr), .m04_axi_arlen(m04_arlen),
        .m04_axi_arsize(m04_arsize), .m04_axi_arburst(m04_arburst), .m04_axi_arlock(m04_arlock), .m04_axi_arcache(m04_arcache), .m04_axi_arprot(m04_arprot),
        .m04_axi_arqos(m04_arqos), .m04_axi_arregion(m04_arregion), .m04_axi_aruser(), .m04_axi_arvalid(m04_arvalid), .m04_axi_arready(m04_arready),
        .m04_axi_rid(m04_rid), .m04_axi_rdata(m04_rdata), .m04_axi_rresp(m04_rresp), .m04_axi_rlast(m04_rlast), .m04_axi_ruser(), .m04_axi_rvalid(m04_rvalid), .m04_axi_rready(m04_rready),

        /* M05 */
        .m05_axi_awid(m05_awid), .m05_axi_awaddr(m05_awaddr), .m05_axi_awlen(m05_awlen), .m05_axi_awsize(m05_awsize), .m05_axi_awburst(m05_awburst),
        .m05_axi_awlock(m05_awlock), .m05_axi_awcache(m05_awcache), .m05_axi_awprot(m05_awprot), .m05_axi_awqos(m05_awqos), .m05_axi_awregion(m05_awregion),
        .m05_axi_awuser(), .m05_axi_awvalid(m05_awvalid), .m05_axi_awready(m05_awready), .m05_axi_wdata(m05_wdata), .m05_axi_wstrb(m05_wstrb),
        .m05_axi_wlast(m05_wlast), .m05_axi_wuser(), .m05_axi_wvalid(m05_wvalid), .m05_axi_wready(m05_wready), .m05_axi_bid(m05_bid), .m05_axi_bresp(m05_bresp),
        .m05_axi_buser(), .m05_axi_bvalid(m05_bvalid), .m05_axi_bready(m05_bready), .m05_axi_arid(m05_arid), .m05_axi_araddr(m05_araddr), .m05_axi_arlen(m05_arlen),
        .m05_axi_arsize(m05_arsize), .m05_axi_arburst(m05_arburst), .m05_axi_arlock(m05_arlock), .m05_axi_arcache(m05_arcache), .m05_axi_arprot(m05_arprot),
        .m05_axi_arqos(m05_arqos), .m05_axi_arregion(m05_arregion), .m05_axi_aruser(), .m05_axi_arvalid(m05_arvalid), .m05_axi_arready(m05_arready),
        .m05_axi_rid(m05_rid), .m05_axi_rdata(m05_rdata), .m05_axi_rresp(m05_rresp), .m05_axi_rlast(m05_rlast), .m05_axi_ruser(), .m05_axi_rvalid(m05_rvalid), .m05_axi_rready(m05_rready),

        /* M06 */
        .m06_axi_awid(m06_awid), .m06_axi_awaddr(m06_awaddr), .m06_axi_awlen(m06_awlen), .m06_axi_awsize(m06_awsize), .m06_axi_awburst(m06_awburst),
        .m06_axi_awlock(m06_awlock), .m06_axi_awcache(m06_awcache), .m06_axi_awprot(m06_awprot), .m06_axi_awqos(m06_awqos), .m06_axi_awregion(m06_awregion),
        .m06_axi_awuser(), .m06_axi_awvalid(m06_awvalid), .m06_axi_awready(m06_awready), .m06_axi_wdata(m06_wdata), .m06_axi_wstrb(m06_wstrb),
        .m06_axi_wlast(m06_wlast), .m06_axi_wuser(), .m06_axi_wvalid(m06_wvalid), .m06_axi_wready(m06_wready), .m06_axi_bid(m06_bid), .m06_axi_bresp(m06_bresp),
        .m06_axi_buser(), .m06_axi_bvalid(m06_bvalid), .m06_axi_bready(m06_bready), .m06_axi_arid(m06_arid), .m06_axi_araddr(m06_araddr), .m06_axi_arlen(m06_arlen),
        .m06_axi_arsize(m06_arsize), .m06_axi_arburst(m06_arburst), .m06_axi_arlock(m06_arlock), .m06_axi_arcache(m06_arcache), .m06_axi_arprot(m06_arprot),
        .m06_axi_arqos(m06_arqos), .m06_axi_arregion(m06_arregion), .m06_axi_aruser(), .m06_axi_arvalid(m06_arvalid), .m06_axi_arready(m06_arready),
        .m06_axi_rid(m06_rid), .m06_axi_rdata(m06_rdata), .m06_axi_rresp(m06_rresp), .m06_axi_rlast(m06_rlast), .m06_axi_ruser(), .m06_axi_rvalid(m06_rvalid), .m06_axi_rready(m06_rready),

        /* M07 */
        .m07_axi_awid(m07_awid), .m07_axi_awaddr(m07_awaddr), .m07_axi_awlen(m07_awlen), .m07_axi_awsize(m07_awsize), .m07_axi_awburst(m07_awburst),
        .m07_axi_awlock(m07_awlock), .m07_axi_awcache(m07_awcache), .m07_axi_awprot(m07_awprot), .m07_axi_awqos(m07_awqos), .m07_axi_awregion(m07_awregion),
        .m07_axi_awuser(), .m07_axi_awvalid(m07_awvalid), .m07_axi_awready(m07_awready), .m07_axi_wdata(m07_wdata), .m07_axi_wstrb(m07_wstrb),
        .m07_axi_wlast(m07_wlast), .m07_axi_wuser(), .m07_axi_wvalid(m07_wvalid), .m07_axi_wready(m07_wready), .m07_axi_bid(m07_bid), .m07_axi_bresp(m07_bresp),
        .m07_axi_buser(), .m07_axi_bvalid(m07_bvalid), .m07_axi_bready(m07_bready), .m07_axi_arid(m07_arid), .m07_axi_araddr(m07_araddr), .m07_axi_arlen(m07_arlen),
        .m07_axi_arsize(m07_arsize), .m07_axi_arburst(m07_arburst), .m07_axi_arlock(m07_arlock), .m07_axi_arcache(m07_arcache), .m07_axi_arprot(m07_arprot),
        .m07_axi_arqos(m07_arqos), .m07_axi_arregion(m07_arregion), .m07_axi_aruser(), .m07_axi_arvalid(m07_arvalid), .m07_axi_arready(m07_arready),
        .m07_axi_rid(m07_rid), .m07_axi_rdata(m07_rdata), .m07_axi_rresp(m07_rresp), .m07_axi_rlast(m07_rlast), .m07_axi_ruser(), .m07_axi_rvalid(m07_rvalid), .m07_axi_rready(m07_rready)
    );

    /* ============================================================
     * UART AXI4 -> AXI4-Lite adapter
     * ============================================================ */
    axi4_to_axi4lite_uart_adapter u_uart_adapter (
        .clk(clk), .rst(rst),

        .s_axi_awid(m02_awid), .s_axi_awaddr(m02_awaddr), .s_axi_awlen(m02_awlen),
        .s_axi_awsize(m02_awsize), .s_axi_awburst(m02_awburst), .s_axi_awlock(m02_awlock),
        .s_axi_awcache(m02_awcache), .s_axi_awprot(m02_awprot), .s_axi_awqos(m02_awqos),
        .s_axi_awregion(m02_awregion), .s_axi_awvalid(m02_awvalid), .s_axi_awready(m02_awready),

        .s_axi_wdata(m02_wdata), .s_axi_wstrb(m02_wstrb), .s_axi_wlast(m02_wlast),
        .s_axi_wvalid(m02_wvalid), .s_axi_wready(m02_wready),

        .s_axi_bid(m02_bid), .s_axi_bresp(m02_bresp), .s_axi_bvalid(m02_bvalid), .s_axi_bready(m02_bready),

        .s_axi_arid(m02_arid), .s_axi_araddr(m02_araddr), .s_axi_arlen(m02_arlen),
        .s_axi_arsize(m02_arsize), .s_axi_arburst(m02_arburst), .s_axi_arlock(m02_arlock),
        .s_axi_arcache(m02_arcache), .s_axi_arprot(m02_arprot), .s_axi_arqos(m02_arqos),
        .s_axi_arregion(m02_arregion), .s_axi_arvalid(m02_arvalid), .s_axi_arready(m02_arready),

        .s_axi_rid(m02_rid), .s_axi_rdata(m02_rdata), .s_axi_rresp(m02_rresp),
        .s_axi_rlast(m02_rlast), .s_axi_rvalid(m02_rvalid), .s_axi_rready(m02_rready),

        .axi_uart_arvalid_i(uart_arvalid_i), .axi_uart_arready_o(uart_arready_o),
        .axi_uart_arid_i(uart_arid_i), .axi_uart_araddr_i(uart_araddr_i),
        .axi_uart_rid_o(uart_rid_o), .axi_uart_rdata_o(uart_rdata_o), .axi_uart_rresp_o(uart_rresp_o),
        .axi_uart_rvalid_o(uart_rvalid_o), .axi_uart_rready_i(uart_rready_i),

        .axi_uart_awvalid_i(uart_awvalid_i), .axi_uart_awready_o(uart_awready_o),
        .axi_uart_awid_i(uart_awid_i), .axi_uart_awaddr_i(uart_awaddr_i),
        .axi_uart_wvalid_i(uart_wvalid_i), .axi_uart_wready_o(uart_wready_o),
        .axi_uart_wdata_i(uart_wdata_i), .axi_uart_wstrb_i(uart_wstrb_i),
        .axi_uart_bid_o(uart_bid_o), .axi_uart_bresp_o(uart_bresp_o),
        .axi_uart_bvalid_o(uart_bvalid_o), .axi_uart_bready_i(uart_bready_i)
    );

    /* ============================================================
     * UART
     * ============================================================ */
    axi_uart_top u_uart (
        .fixed_clk_i(clk),
        .axi_aclk_i(clk),
        .axi_aresetn_i(~rst),

        .axi_arid_i(uart_arid_i),
        .axi_araddr_i(uart_araddr_i),
        .axi_arvalid_i(uart_arvalid_i),
        .axi_arready_o(uart_arready_o),

        .axi_rid_o(uart_rid_o),
        .axi_rdata_o(uart_rdata_o),
        .axi_rresp_o(uart_rresp_o),
        .axi_rvalid_o(uart_rvalid_o),
        .axi_rready_i(uart_rready_i),

        .axi_awid_i(uart_awid_i),
        .axi_awaddr_i(uart_awaddr_i),
        .axi_awvalid_i(uart_awvalid_i),
        .axi_awready_o(uart_awready_o),

        .axi_wdata_i(uart_wdata_i),
        .axi_wstrb_i(uart_wstrb_i),
        .axi_wvalid_i(uart_wvalid_i),
        .axi_wready_o(uart_wready_o),

        .axi_bid_o(uart_bid_o),
        .axi_bresp_o(uart_bresp_o),
        .axi_bvalid_o(uart_bvalid_o),
        .axi_bready_i(uart_bready_i),

        .read_interrupt_o(uart_irq),
        .uart_tx_o(uart_tx),
        .uart_rx_i(uart_rx)
    );

    /* ============================================================
     * WAVEFORM / TRANSACTION MONITORS
     * ============================================================ */
    initial begin
        $dumpfile("tb_lsu_axi_interconnect_uart.vcd");
        $dumpvars(0, tb_lsu_axi_interconnect_uart);
    end

    always @(posedge clk) begin
        if (mst_awvalid && mst_awready)
            $display("[%0t] LSU MASTER -> INTERCONNECT AW  addr=%08h id=%02h",
                     $time, mst_awaddr, mst_awid);

        if (mst_wvalid && mst_wready)
            $display("[%0t] LSU MASTER -> INTERCONNECT W   data=%08h strb=%h",
                     $time, mst_wdata, mst_wstrb);

        if (m02_awvalid && m02_awready)
            $display("[%0t] INTERCONNECT -> UART ADAPTER AW addr=%08h",
                     $time, m02_awaddr);

        if (m02_wvalid && m02_wready)
            $display("[%0t] INTERCONNECT -> UART ADAPTER W  data=%08h",
                     $time, m02_wdata);

        if (m02_bvalid && m02_bready)
            $display("[%0t] UART ADAPTER -> INTERCONNECT B resp=%0d",
                     $time, m02_bresp);

        if (mst_bvalid && mst_bready)
            $display("[%0t] INTERCONNECT -> LSU MASTER B resp=%0d",
                     $time, mst_bresp);

        if (mst_arvalid && mst_arready)
            $display("[%0t] LSU MASTER -> INTERCONNECT AR addr=%08h id=%02h",
                     $time, mst_araddr, mst_arid);

        if (m02_arvalid && m02_arready)
            $display("[%0t] INTERCONNECT -> UART ADAPTER AR addr=%08h",
                     $time, m02_araddr);

        if (m02_rvalid && m02_rready)
            $display("[%0t] UART ADAPTER -> INTERCONNECT R data=%08h resp=%0d",
                     $time, m02_rdata, m02_rresp);

        if (mst_rvalid && mst_rready)
            $display("[%0t] INTERCONNECT -> LSU MASTER R data=%08h resp=%0d last=%b",
                     $time, mst_rdata, mst_rresp, mst_rlast);

        if (uart_tx === 1'b0)
            ; // kept as a convenient waveform signal
    end

    /* ============================================================
     * TEST SEQUENCE
     * ============================================================ */
    task automatic axi_write(input [31:0] addr, input [31:0] data);
    begin
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        cmd_write = 1'b1;
        cmd_addr  = addr;
        cmd_wdata = data;
        cmd_wstrb = 4'b1111;
        cmd_prot  = 3'b000;
        cmd_cache = 4'b0000;
        cmd_qos   = 4'b0000;
        cmd_valid = 1'b1;

        @(posedge clk);
        cmd_valid = 1'b0;

        wait (master_done);
        @(posedge clk);

        $display("[%0t] TEST WRITE addr=%08h data=%08h resp=%0d error=%b",
                 $time, addr, data, master_resp, master_error);

        if (master_error) begin
            $display("ERROR: AXI WRITE failed");
            $finish;
        end
    end
    endtask

    task automatic axi_read(input [31:0] addr);
    begin
        @(posedge clk);
        while (!cmd_ready) @(posedge clk);

        cmd_write = 1'b0;
        cmd_addr  = addr;
        cmd_wdata = 32'd0;
        cmd_wstrb = 4'b0000;
        cmd_prot  = 3'b000;
        cmd_cache = 4'b0000;
        cmd_qos   = 4'b0000;
        cmd_valid = 1'b1;

        @(posedge clk);
        cmd_valid = 1'b0;

        wait (master_done);
        @(posedge clk);

        $display("[%0t] TEST READ  addr=%08h data=%08h resp=%0d error=%b",
                 $time, addr, master_read_data, master_resp, master_error);

        if (master_error) begin
            $display("ERROR: AXI READ failed");
            $finish;
        end
    end
    endtask

    initial begin
        cmd_valid = 1'b0;
        cmd_write = 1'b0;
        cmd_addr  = 32'd0;
        cmd_wdata = 32'd0;
        cmd_wstrb = 4'b1111;
        cmd_prot  = 3'b000;
        cmd_cache = 4'b0000;
        cmd_qos   = 4'b0000;

        /* Reset */
        repeat (20) @(posedge clk);
        rst = 1'b0;
        $display("[%0t] RESET RELEASED", $time);

        /* Allow UART FSMs to leave reset */
        repeat (20) @(posedge clk);

        /*
         * 1. Enable DLAB and configure 8-bit word length.
         *    LCR = 0x83
         */
        axi_write(32'h0002_000C, 32'h0000_0083);

        /*
         * 2. Set a small baud divisor for simulation.
         *    BAUD divisor register = 0x08
         */
        axi_write(32'h0002_0008, 32'd8);

        /*
         * 3. Clear DLAB, keep 8-bit word length.
         *    LCR = 0x03
         */
        axi_write(32'h0002_000C, 32'h0000_0003);

        /*
         * 4. Read LSR.
         */
        axi_read(32'h0002_0014);

        /*
         * 5. Write ASCII 'A' to THR.
         */
        axi_write(32'h0002_0000, 32'h0000_0041);

        /*
         * 6. Read LSR again.
         */
        axi_read(32'h0002_0014);

        /*
         * Give UART TX enough time to serialize the byte.
         */
        repeat (2000) @(posedge clk);

        $display("==================================================");
        $display("LSU AXI -> INTERCONNECT -> ADAPTER -> UART TEST COMPLETE");
        $display("Check tb_lsu_axi_interconnect_uart.vcd");
        $display("UART TX waveform should show the transmitted byte 0x41");
        $display("==================================================");

        $finish;
    end

endmodule

`default_nettype wire
