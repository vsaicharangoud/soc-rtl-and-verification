`resetall
`timescale 1ns / 1ps
`default_nettype none

/*
 * ============================================================================
 * File: veer_ifu_axi64_to_axi32_wrapper.v
 * Project: Reliable Data Transport System SoC
 * Description: Adapts VeeR EL2 IFU 64-bit AXI4 read interface to the 32-bit
 *              AXI4 system interconnect (Port S00).
 *
 * Details:
 *   - VeeR IFU requests 64-bit (8-byte) instruction line beats (ARSIZE = 3'b011, ARLEN = 0).
 *   - This wrapper splits each 8-byte read into two 4-byte (32-bit) reads
 *     (Beat 0 at addr, Beat 1 at addr + 4) on the 32-bit downstream AXI bus.
 *   - Assembles the two 32-bit responses into a single 64-bit response:
 *       s_rdata[63:0] = {beat1_rdata[31:0], beat0_rdata[31:0]}
 *   - IFU does not perform write transactions.
 * ============================================================================
 */

module veer_ifu_axi64_to_axi32_wrapper #(
    parameter integer S_ID_WIDTH = 3,   // pt.IFU_BUS_TAG default = 3
    parameter integer M_ID_WIDTH = 8    // interconnect ID_WIDTH = 8
)(
    input  wire                  clk,
    input  wire                  rst_n,

    // ------------------------------------------------------------------------
    // Slave Interface (from VeeR EL2 IFU - 64-bit)
    // ------------------------------------------------------------------------
    input  wire                  s_axi_arvalid,
    output reg                   s_axi_arready,
    input  wire [S_ID_WIDTH-1:0] s_axi_arid,
    input  wire [31:0]           s_axi_araddr,
    input  wire [3:0]            s_axi_arregion,
    input  wire [7:0]            s_axi_arlen,
    input  wire [2:0]            s_axi_arsize,
    input  wire [1:0]            s_axi_arburst,
    input  wire                  s_axi_arlock,
    input  wire [3:0]            s_axi_arcache,
    input  wire [2:0]            s_axi_arprot,
    input  wire [3:0]            s_axi_arqos,

    output reg                   s_axi_rvalid,
    input  wire                  s_axi_rready,
    output reg  [S_ID_WIDTH-1:0] s_axi_rid,
    output reg  [63:0]           s_axi_rdata,
    output reg  [1:0]            s_axi_rresp,
    output reg                   s_axi_rlast,

    // ------------------------------------------------------------------------
    // Master Interface (to Interconnect S00 - 32-bit)
    // ------------------------------------------------------------------------
    output reg                   m_axi_arvalid,
    input  wire                  m_axi_arready,
    output reg  [M_ID_WIDTH-1:0] m_axi_arid,
    output reg  [31:0]           m_axi_araddr,
    output reg  [3:0]            m_axi_arregion,
    output reg  [7:0]            m_axi_arlen,
    output reg  [2:0]            m_axi_arsize,
    output reg  [1:0]            m_axi_arburst,
    output reg                   m_axi_arlock,
    output reg  [3:0]            m_axi_arcache,
    output reg  [2:0]            m_axi_arprot,
    output reg  [3:0]            m_axi_arqos,

    input  wire                  m_axi_rvalid,
    output reg                   m_axi_rready,
    input  wire [M_ID_WIDTH-1:0] m_axi_rid,
    input  wire [31:0]           m_axi_rdata,
    input  wire [1:0]            m_axi_rresp,
    input  wire                  m_axi_rlast
);

    localparam [2:0]
        ST_IDLE     = 3'd0,
        ST_BEAT0_AR = 3'd1,
        ST_BEAT0_R  = 3'd2,
        ST_BEAT1_AR = 3'd3,
        ST_BEAT1_R  = 3'd4,
        ST_RESP     = 3'd5;

    reg [2:0]            state;
    reg [31:0]           req_addr_reg;
    reg [S_ID_WIDTH-1:0] req_id_reg;
    reg [3:0]            req_region_reg;
    reg [2:0]            req_prot_reg;
    reg [3:0]            req_cache_reg;
    reg [3:0]            req_qos_reg;

    reg [31:0]           beat0_data_reg;
    reg [1:0]            beat0_resp_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state          <= ST_IDLE;
            s_axi_arready  <= 1'b0;
            s_axi_rvalid   <= 1'b0;
            s_axi_rid      <= {S_ID_WIDTH{1'b0}};
            s_axi_rdata    <= 64'd0;
            s_axi_rresp    <= 2'b00;
            s_axi_rlast    <= 1'b0;
            m_axi_arvalid  <= 1'b0;
            m_axi_arid     <= {M_ID_WIDTH{1'b0}};
            m_axi_araddr   <= 32'd0;
            m_axi_arregion <= 4'd0;
            m_axi_arlen    <= 8'd0;
            m_axi_arsize   <= 3'b010; // 4-byte (32-bit)
            m_axi_arburst  <= 2'b01;
            m_axi_arlock   <= 1'b0;
            m_axi_arcache  <= 4'd0;
            m_axi_arprot   <= 3'd0;
            m_axi_arqos    <= 4'd0;
            m_axi_rready   <= 1'b0;
            req_addr_reg   <= 32'd0;
            req_id_reg     <= {S_ID_WIDTH{1'b0}};
            req_region_reg <= 4'd0;
            req_prot_reg   <= 3'd0;
            req_cache_reg  <= 4'd0;
            req_qos_reg    <= 4'd0;
            beat0_data_reg <= 32'd0;
            beat0_resp_reg <= 2'b00;
        end else begin
            case (state)
                ST_IDLE: begin
                    s_axi_rvalid  <= 1'b0;
                    s_axi_rlast   <= 1'b0;
                    s_axi_arready <= 1'b1;

                    if (s_axi_arvalid && s_axi_arready) begin
                        s_axi_arready  <= 1'b0;
                        req_addr_reg   <= {s_axi_araddr[31:3], 3'b000};
                        req_id_reg     <= s_axi_arid;
                        req_region_reg <= s_axi_arregion;
                        req_prot_reg   <= s_axi_arprot;
                        req_cache_reg  <= s_axi_arcache;
                        req_qos_reg    <= s_axi_arqos;

                        // Issue Beat 0 (lower word: addr)
                        m_axi_arvalid  <= 1'b1;
                        m_axi_arid     <= {{(M_ID_WIDTH-S_ID_WIDTH){1'b0}}, s_axi_arid};
                        m_axi_araddr   <= {s_axi_araddr[31:3], 3'b000};
                        m_axi_arregion <= s_axi_arregion;
                        m_axi_arlen    <= 8'd0;
                        m_axi_arsize   <= 3'b010; // 32-bit
                        m_axi_arburst  <= 2'b01;
                        m_axi_arlock   <= 1'b0;
                        m_axi_arcache  <= s_axi_arcache;
                        m_axi_arprot   <= s_axi_arprot;
                        m_axi_arqos    <= s_axi_arqos;
                        m_axi_rready   <= 1'b1;
                        state          <= ST_BEAT0_AR;
                    end
                end

                ST_BEAT0_AR: begin
                    if (m_axi_arready && m_axi_arvalid) begin
                        m_axi_arvalid <= 1'b0;
                        state         <= ST_BEAT0_R;
                    end
                end

                ST_BEAT0_R: begin
                    if (m_axi_rvalid && m_axi_rready) begin
                        beat0_data_reg <= m_axi_rdata;
                        beat0_resp_reg <= m_axi_rresp;

                        // Issue Beat 1 (upper word: addr + 4)
                        m_axi_arvalid <= 1'b1;
                        m_axi_araddr  <= req_addr_reg + 32'd4;
                        state         <= ST_BEAT1_AR;
                    end
                end

                ST_BEAT1_AR: begin
                    if (m_axi_arready && m_axi_arvalid) begin
                        m_axi_arvalid <= 1'b0;
                        state         <= ST_BEAT1_R;
                    end
                end

                ST_BEAT1_R: begin
                    if (m_axi_rvalid && m_axi_rready) begin
                        m_axi_rready <= 1'b0;
                        // Assemble 64-bit result
                        s_axi_rdata  <= {m_axi_rdata, beat0_data_reg};
                        // Worst-case response (if either errored)
                        s_axi_rresp  <= (beat0_resp_reg != 2'b00) ? beat0_resp_reg : m_axi_rresp;
                        s_axi_rid    <= req_id_reg;
                        s_axi_rlast  <= 1'b1;
                        s_axi_rvalid <= 1'b1;
                        state        <= ST_RESP;
                    end
                end

                ST_RESP: begin
                    if (s_axi_rready && s_axi_rvalid) begin
                        s_axi_rvalid <= 1'b0;
                        s_axi_rlast  <= 1'b0;
                        state        <= ST_IDLE;
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule
`resetall
