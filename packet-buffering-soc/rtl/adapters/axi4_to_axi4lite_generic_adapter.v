`resetall
`timescale 1ns / 1ps
`default_nettype none

/*
 * ============================================================================
 * Generic AXI4 to AXI4-Lite Protocol Adapter
 * ============================================================================
 *
 * Description:
 *   Bridges a 32-bit full AXI4 subordinate port (with ID, bursts, WLAST, etc.)
 *   from an AXI4 interconnect to an AXI4-Lite slave peripheral.
 *
 * Key features:
 *   1. Buffers AW and W channels independently, allowing AW and W to arrive
 *      in either order or simultaneously.
 *   2. Presents AWVALID and WVALID to the AXI4-Lite slave, supporting both
 *      standard decoupled AXI4-Lite slaves and slaves requiring joint AW+W.
 *   3. Latching of AWID and ARID to return correct BID and RID responses.
 *   4. Generates single-beat RLAST = 1'b1 for AXI4 interconnect compatibility.
 *   5. Clean reset behavior matching interconnect.
 * ============================================================================
 */

module axi4_to_axi4lite_generic_adapter #(
    parameter integer DATA_WIDTH = 32,
    parameter integer ADDR_WIDTH = 32,
    parameter integer ID_WIDTH   = 8,
    parameter integer STRB_WIDTH = DATA_WIDTH / 8
)(
    input  wire                  clk,
    input  wire                  rst,      // Active-high synchronous reset

    // ------------------------------------------------------------------------
    // AXI4 Subordinate Interface (from Interconnect)
    // ------------------------------------------------------------------------
    input  wire [ID_WIDTH-1:0]   s_axi_awid,
    input  wire [ADDR_WIDTH-1:0] s_axi_awaddr,
    input  wire [7:0]            s_axi_awlen,
    input  wire [2:0]            s_axi_awsize,
    input  wire [1:0]            s_axi_awburst,
    input  wire                  s_axi_awlock,
    input  wire [3:0]            s_axi_awcache,
    input  wire [2:0]            s_axi_awprot,
    input  wire [3:0]            s_axi_awqos,
    input  wire [3:0]            s_axi_awregion,
    input  wire [0:0]            s_axi_awuser,
    input  wire                  s_axi_awvalid,
    output reg                   s_axi_awready,

    input  wire [DATA_WIDTH-1:0] s_axi_wdata,
    input  wire [STRB_WIDTH-1:0] s_axi_wstrb,
    input  wire                  s_axi_wlast,
    input  wire [0:0]            s_axi_wuser,
    input  wire                  s_axi_wvalid,
    output reg                   s_axi_wready,

    output reg  [ID_WIDTH-1:0]   s_axi_bid,
    output reg  [1:0]            s_axi_bresp,
    output wire [0:0]            s_axi_buser,
    output reg                   s_axi_bvalid,
    input  wire                  s_axi_bready,

    input  wire [ID_WIDTH-1:0]   s_axi_arid,
    input  wire [ADDR_WIDTH-1:0] s_axi_araddr,
    input  wire [7:0]            s_axi_arlen,
    input  wire [2:0]            s_axi_arsize,
    input  wire [1:0]            s_axi_arburst,
    input  wire                  s_axi_arlock,
    input  wire [3:0]            s_axi_arcache,
    input  wire [2:0]            s_axi_arprot,
    input  wire [3:0]            s_axi_arqos,
    input  wire [3:0]            s_axi_arregion,
    input  wire [0:0]            s_axi_aruser,
    input  wire                  s_axi_arvalid,
    output reg                   s_axi_arready,

    output reg  [ID_WIDTH-1:0]   s_axi_rid,
    output reg  [DATA_WIDTH-1:0] s_axi_rdata,
    output reg  [1:0]            s_axi_rresp,
    output reg                   s_axi_rlast,
    output wire [0:0]            s_axi_ruser,
    output reg                   s_axi_rvalid,
    input  wire                  s_axi_rready,

    // ------------------------------------------------------------------------
    // AXI4-Lite Master Interface (to Peripheral IP)
    // ------------------------------------------------------------------------
    output reg  [ADDR_WIDTH-1:0] m_axil_awaddr,
    output reg  [2:0]            m_axil_awprot,
    output reg                   m_axil_awvalid,
    input  wire                  m_axil_awready,

    output reg  [DATA_WIDTH-1:0] m_axil_wdata,
    output reg  [STRB_WIDTH-1:0] m_axil_wstrb,
    output reg                   m_axil_wvalid,
    input  wire                  m_axil_wready,

    input  wire [1:0]            m_axil_bresp,
    input  wire                  m_axil_bvalid,
    output reg                   m_axil_bready,

    output reg  [ADDR_WIDTH-1:0] m_axil_araddr,
    output reg  [2:0]            m_axil_arprot,
    output reg                   m_axil_arvalid,
    input  wire                  m_axil_arready,

    input  wire [DATA_WIDTH-1:0] m_axil_rdata,
    input  wire [1:0]            m_axil_rresp,
    input  wire                  m_axil_rvalid,
    output reg                   m_axil_rready
);

    assign s_axi_buser = 1'b0;
    assign s_axi_ruser = 1'b0;

    // ------------------------------------------------------------------------
    // Write FSM
    // ------------------------------------------------------------------------
    localparam [2:0]
        WR_IDLE  = 3'd0,
        WR_REQ   = 3'd1,
        WR_WAIT  = 3'd2,
        WR_RESP  = 3'd3;

    reg [2:0] wr_state;
    reg       aw_captured;
    reg       w_captured;
    reg       m_aw_done;
    reg       m_w_done;

    always @(posedge clk) begin
        if (rst) begin
            wr_state        <= WR_IDLE;
            s_axi_awready   <= 1'b0;
            s_axi_wready    <= 1'b0;
            s_axi_bvalid    <= 1'b0;
            s_axi_bid       <= {ID_WIDTH{1'b0}};
            s_axi_bresp     <= 2'b00;
            m_axil_awaddr   <= {ADDR_WIDTH{1'b0}};
            m_axil_awprot   <= 3'b000;
            m_axil_awvalid  <= 1'b0;
            m_axil_wdata    <= {DATA_WIDTH{1'b0}};
            m_axil_wstrb    <= {STRB_WIDTH{1'b0}};
            m_axil_wvalid   <= 1'b0;
            m_axil_bready   <= 1'b0;
            aw_captured     <= 1'b0;
            w_captured      <= 1'b0;
            m_aw_done       <= 1'b0;
            m_w_done        <= 1'b0;
        end else begin
            case (wr_state)
                WR_IDLE: begin
                    s_axi_bvalid <= 1'b0;
                    m_aw_done    <= 1'b0;
                    m_w_done     <= 1'b0;

                    // Capture AW if valid
                    if (!aw_captured) begin
                        s_axi_awready <= 1'b1;
                        if (s_axi_awvalid && s_axi_awready) begin
                            m_axil_awaddr <= s_axi_awaddr;
                            m_axil_awprot <= s_axi_awprot;
                            s_axi_bid     <= s_axi_awid;
                            aw_captured   <= 1'b1;
                            s_axi_awready <= 1'b0;
                        end
                    end

                    // Capture W if valid
                    if (!w_captured) begin
                        s_axi_wready <= 1'b1;
                        if (s_axi_wvalid && s_axi_wready) begin
                            m_axil_wdata <= s_axi_wdata;
                            m_axil_wstrb <= s_axi_wstrb;
                            w_captured   <= 1'b1;
                            s_axi_wready <= 1'b0;
                        end
                    end

                    // Once both AW and W are captured, proceed to request
                    if ((aw_captured || (s_axi_awvalid && s_axi_awready)) &&
                        (w_captured  || (s_axi_wvalid  && s_axi_wready))) begin
                        s_axi_awready  <= 1'b0;
                        s_axi_wready   <= 1'b0;
                        m_axil_awvalid <= 1'b1;
                        m_axil_wvalid  <= 1'b1;
                        m_axil_bready  <= 1'b1;
                        wr_state       <= WR_REQ;
                    end
                end

                WR_REQ: begin
                    // Check slave acceptance of AW and W
                    if (m_axil_awready && m_axil_awvalid) begin
                        m_axil_awvalid <= 1'b0;
                        m_aw_done      <= 1'b1;
                    end
                    if (m_axil_wready && m_axil_wvalid) begin
                        m_axil_wvalid  <= 1'b0;
                        m_w_done       <= 1'b1;
                    end

                    if ((m_aw_done || (m_axil_awready && m_axil_awvalid)) &&
                        (m_w_done  || (m_axil_wready  && m_axil_wvalid))) begin
                        m_axil_awvalid <= 1'b0;
                        m_axil_wvalid  <= 1'b0;
                        wr_state       <= WR_WAIT;
                    end
                end

                WR_WAIT: begin
                    // Wait for slave B response
                    if (m_axil_bvalid && m_axil_bready) begin
                        m_axil_bready <= 1'b0;
                        s_axi_bresp   <= m_axil_bresp;
                        s_axi_bvalid  <= 1'b1;
                        aw_captured   <= 1'b0;
                        w_captured    <= 1'b0;
                        wr_state      <= WR_RESP;
                    end
                end

                WR_RESP: begin
                    // Upstream master handshake
                    if (s_axi_bready && s_axi_bvalid) begin
                        s_axi_bvalid <= 1'b0;
                        wr_state     <= WR_IDLE;
                    end
                end

                default: wr_state <= WR_IDLE;
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // Read FSM
    // ------------------------------------------------------------------------
    localparam [1:0]
        RD_IDLE = 2'd0,
        RD_REQ  = 2'd1,
        RD_RESP = 2'd2;

    reg [1:0] rd_state;

    always @(posedge clk) begin
        if (rst) begin
            rd_state       <= RD_IDLE;
            s_axi_arready  <= 1'b0;
            s_axi_rid      <= {ID_WIDTH{1'b0}};
            s_axi_rdata    <= {DATA_WIDTH{1'b0}};
            s_axi_rresp    <= 2'b00;
            s_axi_rlast    <= 1'b0;
            s_axi_rvalid   <= 1'b0;
            m_axil_araddr  <= {ADDR_WIDTH{1'b0}};
            m_axil_arprot  <= 3'b000;
            m_axil_arvalid <= 1'b0;
            m_axil_rready  <= 1'b0;
        end else begin
            case (rd_state)
                RD_IDLE: begin
                    s_axi_rvalid  <= 1'b0;
                    s_axi_rlast   <= 1'b0;
                    s_axi_arready <= 1'b1;

                    if (s_axi_arvalid && s_axi_arready) begin
                        m_axil_araddr  <= s_axi_araddr;
                        m_axil_arprot  <= s_axi_arprot;
                        s_axi_rid      <= s_axi_arid;
                        s_axi_arready  <= 1'b0;
                        m_axil_arvalid <= 1'b1;
                        m_axil_rready  <= 1'b1;
                        rd_state       <= RD_REQ;
                    end
                end

                RD_REQ: begin
                    if (m_axil_arready && m_axil_arvalid) begin
                        m_axil_arvalid <= 1'b0;
                    end

                    if (m_axil_rvalid && m_axil_rready) begin
                        m_axil_arvalid <= 1'b0;
                        m_axil_rready  <= 1'b0;
                        s_axi_rdata    <= m_axil_rdata;
                        s_axi_rresp    <= m_axil_rresp;
                        s_axi_rlast    <= 1'b1;
                        s_axi_rvalid   <= 1'b1;
                        rd_state       <= RD_RESP;
                    end
                end

                RD_RESP: begin
                    if (s_axi_rready && s_axi_rvalid) begin
                        s_axi_rvalid <= 1'b0;
                        s_axi_rlast  <= 1'b0;
                        rd_state     <= RD_IDLE;
                    end
                end

                default: rd_state <= RD_IDLE;
            endcase
        end
    end

endmodule
`resetall
