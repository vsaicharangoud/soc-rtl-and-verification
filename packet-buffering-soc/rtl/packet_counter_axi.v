`timescale 1ns / 1ps
`default_nettype none

// Packet Counter AXI4 subordinate IP
// Intended for M07 of axi_interconnect_wrap_3x8:
//   Base address: 0x0002_5000
//   Address window: 0x0002_5000 - 0x0002_5FFF
//
// Register offsets are local offsets within the decoded M07 window.
// This peripheral supports single-beat, 32-bit register accesses only.
// AXI4 bursts (AWLEN/ARLEN != 0), misaligned accesses, and unmapped offsets
// return SLVERR. Event inputs must be one-cycle pulses synchronous to clk.
// Events generated in other clock domains must be safely synchronized/pulsed
// before connecting to this module.

module packet_counter_axi #(
    parameter integer DATA_WIDTH = 32,
    parameter integer ADDR_WIDTH = 32,
    parameter integer ID_WIDTH   = 8,
    parameter integer STRB_WIDTH = DATA_WIDTH/8,
    parameter integer USER_WIDTH = 1,
    parameter integer COUNTER_WIDTH = 32
) (
    input wire clk,
    input wire rst, // active-high synchronous reset, matching interconnect wrapper

    // Packet event inputs (one-cycle pulses in clk domain)
    input wire packet_received,
    input wire packet_processed,
    input wire crc_error,
    input wire fifo_overflow,

    // AXI4 write address channel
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
    input  wire [USER_WIDTH-1:0] s_axi_awuser,
    input  wire                  s_axi_awvalid,
    output wire                  s_axi_awready,

    // AXI4 write data channel
    input  wire [DATA_WIDTH-1:0] s_axi_wdata,
    input  wire [STRB_WIDTH-1:0] s_axi_wstrb,
    input  wire                  s_axi_wlast,
    input  wire [USER_WIDTH-1:0] s_axi_wuser,
    input  wire                  s_axi_wvalid,
    output wire                  s_axi_wready,

    // AXI4 write response channel
    output reg  [ID_WIDTH-1:0]   s_axi_bid,
    output reg  [1:0]            s_axi_bresp,
    output reg  [USER_WIDTH-1:0] s_axi_buser,
    output reg                   s_axi_bvalid,
    input  wire                  s_axi_bready,

    // AXI4 read address channel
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
    input  wire [USER_WIDTH-1:0] s_axi_aruser,
    input  wire                  s_axi_arvalid,
    output wire                  s_axi_arready,

    // AXI4 read data channel
    output reg  [ID_WIDTH-1:0]   s_axi_rid,
    output reg  [DATA_WIDTH-1:0] s_axi_rdata,
    output reg  [1:0]            s_axi_rresp,
    output reg                   s_axi_rlast,
    output reg  [USER_WIDTH-1:0] s_axi_ruser,
    output reg                   s_axi_rvalid,
    input  wire                  s_axi_rready,

    output wire                  irq_o
);

    // Local register offsets
    localparam [7:0] REG_CONTROL       = 8'h00; // bit 0 enable, bit 1 clear (write-one pulse)
    localparam [7:0] REG_STATUS        = 8'h04; // bit 0 enabled, bit 1 any count nonzero
    localparam [7:0] REG_RX_COUNT      = 8'h08;
    localparam [7:0] REG_PROCESSED     = 8'h0C;
    localparam [7:0] REG_CRC_ERRORS    = 8'h10;
    localparam [7:0] REG_FIFO_OVERFLOW = 8'h14;
    localparam [1:0] AXI_OKAY   = 2'b00;
    localparam [1:0] AXI_SLVERR = 2'b10;

    reg enable_reg;
    reg [COUNTER_WIDTH-1:0] rx_count;
    reg [COUNTER_WIDTH-1:0] processed_count;
    reg [COUNTER_WIDTH-1:0] crc_error_count;
    reg [COUNTER_WIDTH-1:0] fifo_overflow_count;

    // Independently capture AW and W because AXI allows them to arrive
    // in different cycles.
    reg aw_captured;
    reg w_captured;
    reg [ID_WIDTH-1:0] awid_hold;
    reg [ADDR_WIDTH-1:0] awaddr_hold;
    reg [7:0] awlen_hold;
    reg [2:0] awsize_hold;
    reg [1:0] awburst_hold;
    reg [DATA_WIDTH-1:0] wdata_hold;
    reg [STRB_WIDTH-1:0] wstrb_hold;
    reg wlast_hold;

    reg [ADDR_WIDTH-1:0] read_addr_hold;
    reg [ID_WIDTH-1:0] read_id_hold;
    reg [7:0] read_len_hold;
    reg [2:0] read_size_hold;
    reg [1:0] read_burst_hold;

    wire write_fire = aw_captured && w_captured && !s_axi_bvalid;
    wire [ADDR_WIDTH-1:0] effective_awaddr = aw_captured ? awaddr_hold : s_axi_awaddr;
    wire [DATA_WIDTH-1:0] effective_wdata = w_captured ? wdata_hold : s_axi_wdata;
    wire [STRB_WIDTH-1:0] effective_wstrb = w_captured ? wstrb_hold : s_axi_wstrb;

    wire [7:0] wr_offset = effective_awaddr[7:0];
    wire [7:0] rd_offset = read_addr_hold[7:0];

    wire [COUNTER_WIDTH-1:0] one_count = {{(COUNTER_WIDTH-1){1'b0}}, 1'b1};
    wire any_count_nonzero = (rx_count != 0) ||
                             (processed_count != 0) ||
                             (crc_error_count != 0) ||
                             (fifo_overflow_count != 0);

    // Ready is asserted independently for AW and W. At most one write response
    // is outstanding, which is sufficient for a small peripheral register bank.
    assign s_axi_awready = !aw_captured && !s_axi_bvalid;
    assign s_axi_wready  = !w_captured  && !s_axi_bvalid;
    assign s_axi_arready = !s_axi_rvalid;
    assign irq_o = 1'b0; // Optional interrupt is not enabled in this baseline.

    // Byte-strobe merge for the CONTROL register's enable bit.
    wire enable_write_value =
        effective_wstrb[0] ? effective_wdata[0] : enable_reg;

    integer i;
    always @(posedge clk) begin
        if (rst) begin
            enable_reg          <= 1'b0;
            rx_count            <= {COUNTER_WIDTH{1'b0}};
            processed_count     <= {COUNTER_WIDTH{1'b0}};
            crc_error_count     <= {COUNTER_WIDTH{1'b0}};
            fifo_overflow_count <= {COUNTER_WIDTH{1'b0}};

            aw_captured <= 1'b0;
            w_captured  <= 1'b0;
            awid_hold   <= {ID_WIDTH{1'b0}};
            awaddr_hold <= {ADDR_WIDTH{1'b0}};
            awlen_hold  <= 8'd0;
            awsize_hold <= 3'd0;
            awburst_hold <= 2'd0;
            wdata_hold  <= {DATA_WIDTH{1'b0}};
            wstrb_hold  <= {STRB_WIDTH{1'b0}};
            wlast_hold  <= 1'b0;

            s_axi_bid   <= {ID_WIDTH{1'b0}};
            s_axi_bresp <= AXI_OKAY;
            s_axi_buser <= {USER_WIDTH{1'b0}};
            s_axi_bvalid <= 1'b0;

            read_addr_hold <= {ADDR_WIDTH{1'b0}};
            read_id_hold   <= {ID_WIDTH{1'b0}};
            read_len_hold  <= 8'd0;
            read_size_hold <= 3'd0;
            read_burst_hold <= 2'd0;

            s_axi_rid   <= {ID_WIDTH{1'b0}};
            s_axi_rdata <= {DATA_WIDTH{1'b0}};
            s_axi_rresp <= AXI_OKAY;
            s_axi_rlast <= 1'b0;
            s_axi_ruser <= {USER_WIDTH{1'b0}};
            s_axi_rvalid <= 1'b0;
        end else begin
            // Capture write address and write data independently.
            if (s_axi_awvalid && s_axi_awready) begin
                aw_captured <= 1'b1;
                awid_hold   <= s_axi_awid;
                awaddr_hold <= s_axi_awaddr;
                awlen_hold  <= s_axi_awlen;
                awsize_hold <= s_axi_awsize;
                awburst_hold <= s_axi_awburst;
            end
            if (s_axi_wvalid && s_axi_wready) begin
                w_captured <= 1'b1;
                wdata_hold <= s_axi_wdata;
                wstrb_hold <= s_axi_wstrb;
                wlast_hold <= s_axi_wlast;
            end

            // Complete a single-beat write when both AW and W have been captured.
            if (write_fire) begin
                s_axi_bid <= awid_hold;
                s_axi_buser <= {USER_WIDTH{1'b0}};
                s_axi_bvalid <= 1'b1;

                if ((awlen_hold != 0) || (awsize_hold != 3'd2) ||
                    (awburst_hold == 2'b11) || !wlast_hold ||
                    (awaddr_hold[1:0] != 2'b00)) begin
                    s_axi_bresp <= AXI_SLVERR;
                end else begin
                    case (wr_offset)
                        REG_CONTROL: begin
                            if (effective_wstrb[0])
                                enable_reg <= enable_write_value;
                            // CLEAR is a write-one command in byte lane 0.
                            if (effective_wstrb[0] && effective_wdata[1]) begin
                                rx_count            <= {COUNTER_WIDTH{1'b0}};
                                processed_count     <= {COUNTER_WIDTH{1'b0}};
                                crc_error_count     <= {COUNTER_WIDTH{1'b0}};
                                fifo_overflow_count <= {COUNTER_WIDTH{1'b0}};
                            end
                            s_axi_bresp <= AXI_OKAY;
                        end
                        REG_STATUS,
                        REG_RX_COUNT,
                        REG_PROCESSED,
                        REG_CRC_ERRORS,
                        REG_FIFO_OVERFLOW: begin
                            // Read-only registers: writes are rejected.
                            s_axi_bresp <= AXI_SLVERR;
                        end
                        default: s_axi_bresp <= AXI_SLVERR;
                    endcase
                end
            end

            // Event counting. A clear command in this cycle has priority.
            // The write decode is evaluated from the captured address/data.
            if (enable_reg && !(
                write_fire &&
                (wr_offset == REG_CONTROL) &&
                effective_wstrb[0] && effective_wdata[1] &&
                (awlen_hold == 0) && (awsize_hold == 3'd2) &&
                (awaddr_hold[1:0] == 2'b00) && wlast_hold
            )) begin
                if (packet_received)
                    rx_count <= rx_count + one_count;
                if (packet_processed)
                    processed_count <= processed_count + one_count;
                if (crc_error)
                    crc_error_count <= crc_error_count + one_count;
                if (fifo_overflow)
                    fifo_overflow_count <= fifo_overflow_count + one_count;
            end

            if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
                aw_captured <= 1'b0;
                w_captured  <= 1'b0;
            end

            // Read address capture and single-cycle register response.
            if (s_axi_arvalid && s_axi_arready) begin
                read_addr_hold <= s_axi_araddr;
                read_id_hold   <= s_axi_arid;
                read_len_hold  <= s_axi_arlen;
                read_size_hold <= s_axi_arsize;
                read_burst_hold <= s_axi_arburst;

                s_axi_rid <= s_axi_arid;
                s_axi_ruser <= {USER_WIDTH{1'b0}};
                s_axi_rlast <= 1'b1;
                s_axi_rvalid <= 1'b1;

                if ((s_axi_araddr[1:0] != 2'b00) ||
                    (s_axi_arsize != 3'd2) ||
                    (s_axi_arlen != 0) ||
                    (s_axi_arburst == 2'b11)) begin
                    s_axi_rdata <= {DATA_WIDTH{1'b0}};
                    s_axi_rresp <= AXI_SLVERR;
                end else begin
                    case (s_axi_araddr[7:0])
                        REG_CONTROL: begin
                            s_axi_rdata <= {{(DATA_WIDTH-1){1'b0}}, enable_reg};
                            s_axi_rresp <= AXI_OKAY;
                        end
                        REG_STATUS: begin
                            s_axi_rdata <= {{(DATA_WIDTH-2){1'b0}}, any_count_nonzero, enable_reg};
                            s_axi_rresp <= AXI_OKAY;
                        end
                        REG_RX_COUNT: begin
                            s_axi_rdata <= rx_count;
                            s_axi_rresp <= AXI_OKAY;
                        end
                        REG_PROCESSED: begin
                            s_axi_rdata <= processed_count;
                            s_axi_rresp <= AXI_OKAY;
                        end
                        REG_CRC_ERRORS: begin
                            s_axi_rdata <= crc_error_count;
                            s_axi_rresp <= AXI_OKAY;
                        end
                        REG_FIFO_OVERFLOW: begin
                            s_axi_rdata <= fifo_overflow_count;
                            s_axi_rresp <= AXI_OKAY;
                        end
                        default: begin
                            s_axi_rdata <= {DATA_WIDTH{1'b0}};
                            s_axi_rresp <= AXI_SLVERR;
                        end
                    endcase
                end
            end

            if (s_axi_rvalid && s_axi_rready)
                s_axi_rvalid <= 1'b0;
        end
    end

endmodule

`default_nettype wire
