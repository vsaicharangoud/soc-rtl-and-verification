`resetall
`timescale 1ns / 1ps
`default_nettype none

/*
 * ============================================================================
 * File: soc_top.v
 * Project: Reliable Data Transport System SoC
 * Description: Top-Level SoC Module.
 *              Integrates:
 *                1. VeeR EL2 RISC-V Processor Core Subsystem (RV32IMC)
 *                   with ICCM (64KB), DCCM (64KB), ICache (16KB), LSU & IFU
 *                   64-to-32 AXI4 bridges, and PIC interrupt aggregation.
 *                2. 3-Master x 8-Slave AXI4 Interconnect (axi_interconnect_wrap_3x8)
 *                3. Slot M00: 64KB Instruction RAM (axi_ram @ 0x0000_0000)
 *                4. Slot M01: 64KB Data RAM (axi_ram @ 0x0001_0000)
 *                5. Slot M02: 16550-compatible UART IP (axi_uart_top @ 0x0002_0000)
 *                6. Slot M03: 32-bit Timer / Counter IP (timer_top @ 0x0002_1000)
 *                7. Slot M04: 32-bit GPIO IP (gpio_top @ 0x0002_2000)
 *                8. Slot M05: Async Packet FIFO IP (packet_fifo_top @ 0x0002_3000)
 *                9. Slot M06: Hardware CRC-32 Checker IP (crc_top @ 0x0002_4000)
 *               10. Slot M07: Packet Counter IP (packet_counter_axi @ 0x0002_5000)
 *               11. Integrated Packet Datapath:
 *                   Packet Source -> Packet FIFO -> CRC-32 Checker
 *                   Event pulses routed to Packet Counter
 * ============================================================================
 */

module soc_top #(
    parameter integer DATA_WIDTH                 = 32,
    parameter integer ADDR_WIDTH                 = 32,
    parameter integer ID_WIDTH                   = 8,
    parameter [31:0]  RESET_VEC                  = 32'h0000_0000,
    parameter integer USE_INTERNAL_PACKET_SOURCE = 1,
    parameter         INIT_INSTR_HEX_FILE        = "",
    parameter         INIT_DATA_HEX_FILE         = ""
)(
    // ------------------------------------------------------------------------
    // Clock and Reset
    // ------------------------------------------------------------------------
    input  wire                  clk,
    input  wire                  rst_n,      // Active-low asynchronous/synchronous reset

    // ------------------------------------------------------------------------
    // External UART Serial Interface
    // ------------------------------------------------------------------------
    input  wire                  uart_rx_i,
    output wire                  uart_tx_o,

    // ------------------------------------------------------------------------
    // External GPIO Pins
    // ------------------------------------------------------------------------
    input  wire [31:0]           gpio_i,
    output wire [31:0]           gpio_o,
    output wire [31:0]           gpio_dir_o,

    // ------------------------------------------------------------------------
    // Timer Peripheral Hardware Outputs
    // ------------------------------------------------------------------------
    output wire                  timer_irq_o,
    output wire                  timer_match_o,
    output wire                  timer_pwm_o,

    // ------------------------------------------------------------------------
    // External Packet Stream In (used when USE_INTERNAL_PACKET_SOURCE == 0)
    // ------------------------------------------------------------------------
    input  wire [31:0]           ext_axis_tdata,
    input  wire [3:0]            ext_axis_tkeep,
    input  wire                  ext_axis_tlast,
    input  wire                  ext_axis_tvalid,
    output wire                  ext_axis_tready,

    // ------------------------------------------------------------------------
    // Datapath Status Flags & Event Outputs
    // ------------------------------------------------------------------------
    output wire                  fifo_full_o,
    output wire                  fifo_empty_o,
    output wire                  fifo_overflow_o,
    output wire                  crc_pass_o,
    output wire                  crc_error_o,
    output wire                  crc_done_o,
    output wire                  crc_busy_o,
    output wire                  packet_received_o,
    output wire                  packet_processed_o,

    // ------------------------------------------------------------------------
    // CPU Trace & Execution Monitoring
    // ------------------------------------------------------------------------
    output wire [31:0]           trace_pc_o,
    output wire [31:0]           trace_insn_o,
    output wire                  trace_valid_o
);

    // Synchronous active-high reset for interconnect & peripherals
    wire rst = !rst_n;

    // ------------------------------------------------------------------------
    // Interrupt Signals to Processor PIC
    // ------------------------------------------------------------------------
    wire gpio_irq_sig;
    wire fifo_irq_sig;
    wire crc_irq_sig;
    wire uart_irq_sig;
    wire counter_irq_sig;

    // ------------------------------------------------------------------------
    // Master Port S00 (IFU 32-bit AXI4)
    // ------------------------------------------------------------------------
    wire [ID_WIDTH-1:0]   s00_axi_arid;
    wire [ADDR_WIDTH-1:0] s00_axi_araddr;
    wire [7:0]            s00_axi_arlen;
    wire [2:0]            s00_axi_arsize;
    wire [1:0]            s00_axi_arburst;
    wire                  s00_axi_arlock;
    wire [3:0]            s00_axi_arcache;
    wire [2:0]            s00_axi_arprot;
    wire [3:0]            s00_axi_arqos;
    wire [3:0]            s00_axi_arregion;
    wire                  s00_axi_arvalid;
    wire                  s00_axi_arready;

    wire [ID_WIDTH-1:0]   s00_axi_rid;
    wire [DATA_WIDTH-1:0] s00_axi_rdata;
    wire [1:0]            s00_axi_rresp;
    wire                  s00_axi_rlast;
    wire                  s00_axi_rvalid;
    wire                  s00_axi_rready;

    // ------------------------------------------------------------------------
    // Master Port S01 (LSU 32-bit AXI4)
    // ------------------------------------------------------------------------
    wire [ID_WIDTH-1:0]   s01_axi_awid;
    wire [ADDR_WIDTH-1:0] s01_axi_awaddr;
    wire [7:0]            s01_axi_awlen;
    wire [2:0]            s01_axi_awsize;
    wire [1:0]            s01_axi_awburst;
    wire                  s01_axi_awlock;
    wire [3:0]            s01_axi_awcache;
    wire [2:0]            s01_axi_awprot;
    wire [3:0]            s01_axi_awqos;
    wire [3:0]            s01_axi_awregion;
    wire                  s01_axi_awvalid;
    wire                  s01_axi_awready;

    wire [DATA_WIDTH-1:0] s01_axi_wdata;
    wire [3:0]            s01_axi_wstrb;
    wire                  s01_axi_wlast;
    wire                  s01_axi_wvalid;
    wire                  s01_axi_wready;

    wire [ID_WIDTH-1:0]   s01_axi_bid;
    wire [1:0]            s01_axi_bresp;
    wire                  s01_axi_bvalid;
    wire                  s01_axi_bready;

    wire [ID_WIDTH-1:0]   s01_axi_arid;
    wire [ADDR_WIDTH-1:0] s01_axi_araddr;
    wire [7:0]            s01_axi_arlen;
    wire [2:0]            s01_axi_arsize;
    wire [1:0]            s01_axi_arburst;
    wire                  s01_axi_arlock;
    wire [3:0]            s01_axi_arcache;
    wire [2:0]            s01_axi_arprot;
    wire [3:0]            s01_axi_arqos;
    wire [3:0]            s01_axi_arregion;
    wire                  s01_axi_arvalid;
    wire                  s01_axi_arready;

    wire [ID_WIDTH-1:0]   s01_axi_rid;
    wire [DATA_WIDTH-1:0] s01_axi_rdata;
    wire [1:0]            s01_axi_rresp;
    wire                  s01_axi_rlast;
    wire                  s01_axi_rvalid;
    wire                  s01_axi_rready;

    // ------------------------------------------------------------------------
    // Instantiate VeeR EL2 CPU Subsystem
    // ------------------------------------------------------------------------
    veer_cpu_subsystem u_cpu_subsystem (
        .clk                   (clk),
        .rst_n                 (rst_n),
        .rst_vec               (RESET_VEC[31:1]),

        // Interrupt inputs from peripherals
        .timer_irq             (timer_irq_o),
        .gpio_irq              (gpio_irq_sig),
        .fifo_irq              (fifo_irq_sig),
        .crc_irq               (crc_irq_sig),
        .uart_irq              (uart_irq_sig),
        .counter_irq           (counter_irq_sig),

        // IFU Master port -> Interconnect S00
        .m_ifu_axi_arid        (s00_axi_arid),
        .m_ifu_axi_araddr      (s00_axi_araddr),
        .m_ifu_axi_arlen       (s00_axi_arlen),
        .m_ifu_axi_arsize      (s00_axi_arsize),
        .m_ifu_axi_arburst     (s00_axi_arburst),
        .m_ifu_axi_arlock      (s00_axi_arlock),
        .m_ifu_axi_arcache     (s00_axi_arcache),
        .m_ifu_axi_arprot      (s00_axi_arprot),
        .m_ifu_axi_arqos       (s00_axi_arqos),
        .m_ifu_axi_arregion    (s00_axi_arregion),
        .m_ifu_axi_arvalid     (s00_axi_arvalid),
        .m_ifu_axi_arready     (s00_axi_arready),
        .m_ifu_axi_rid         (s00_axi_rid),
        .m_ifu_axi_rdata       (s00_axi_rdata),
        .m_ifu_axi_rresp       (s00_axi_rresp),
        .m_ifu_axi_rlast       (s00_axi_rlast),
        .m_ifu_axi_rvalid      (s00_axi_rvalid),
        .m_ifu_axi_rready      (s00_axi_rready),

        // LSU Master port -> Interconnect S01
        .m_lsu_axi_awid        (s01_axi_awid),
        .m_lsu_axi_awaddr      (s01_axi_awaddr),
        .m_lsu_axi_awlen       (s01_axi_awlen),
        .m_lsu_axi_awsize      (s01_axi_awsize),
        .m_lsu_axi_awburst     (s01_axi_awburst),
        .m_lsu_axi_awlock      (s01_axi_awlock),
        .m_lsu_axi_awcache     (s01_axi_awcache),
        .m_lsu_axi_awprot      (s01_axi_awprot),
        .m_lsu_axi_awqos       (s01_axi_awqos),
        .m_lsu_axi_awregion    (s01_axi_awregion),
        .m_lsu_axi_awvalid     (s01_axi_awvalid),
        .m_lsu_axi_awready     (s01_axi_awready),
        .m_lsu_axi_wdata       (s01_axi_wdata),
        .m_lsu_axi_wstrb       (s01_axi_wstrb),
        .m_lsu_axi_wlast       (s01_axi_wlast),
        .m_lsu_axi_wvalid      (s01_axi_wvalid),
        .m_lsu_axi_wready      (s01_axi_wready),
        .m_lsu_axi_bid         (s01_axi_bid),
        .m_lsu_axi_bresp       (s01_axi_bresp),
        .m_lsu_axi_bvalid      (s01_axi_bvalid),
        .m_lsu_axi_bready      (s01_axi_bready),
        .m_lsu_axi_arid        (s01_axi_arid),
        .m_lsu_axi_araddr      (s01_axi_araddr),
        .m_lsu_axi_arlen       (s01_axi_arlen),
        .m_lsu_axi_arsize      (s01_axi_arsize),
        .m_lsu_axi_arburst     (s01_axi_arburst),
        .m_lsu_axi_arlock      (s01_axi_arlock),
        .m_lsu_axi_arcache     (s01_axi_arcache),
        .m_lsu_axi_arprot      (s01_axi_arprot),
        .m_lsu_axi_arqos       (s01_axi_arqos),
        .m_lsu_axi_arregion    (s01_axi_arregion),
        .m_lsu_axi_arvalid     (s01_axi_arvalid),
        .m_lsu_axi_arready     (s01_axi_arready),
        .m_lsu_axi_rid         (s01_axi_rid),
        .m_lsu_axi_rdata       (s01_axi_rdata),
        .m_lsu_axi_rresp       (s01_axi_rresp),
        .m_lsu_axi_rlast       (s01_axi_rlast),
        .m_lsu_axi_rvalid      (s01_axi_rvalid),
        .m_lsu_axi_rready      (s01_axi_rready),

        // Trace outputs
        .trace_rv_i_insn_ip    (trace_insn_o),
        .trace_rv_i_address_ip (trace_pc_o),
        .trace_rv_i_valid_ip   (trace_valid_o)
    );

    // ------------------------------------------------------------------------
    // Interconnect Subordinate Port Wires (M00 .. M07)
    // ------------------------------------------------------------------------
    // M00: Instruction RAM
    wire [ID_WIDTH-1:0]   m00_awid;
    wire [ADDR_WIDTH-1:0] m00_awaddr;
    wire [7:0]            m00_awlen;
    wire [2:0]            m00_awsize;
    wire [1:0]            m00_awburst;
    wire                  m00_awlock;
    wire [3:0]            m00_awcache;
    wire [2:0]            m00_awprot;
    wire [3:0]            m00_awqos;
    wire [3:0]            m00_awregion;
    wire                  m00_awvalid;
    wire                  m00_awready;
    wire [DATA_WIDTH-1:0] m00_wdata;
    wire [3:0]            m00_wstrb;
    wire                  m00_wlast;
    wire                  m00_wvalid;
    wire                  m00_wready;
    wire [ID_WIDTH-1:0]   m00_bid;
    wire [1:0]            m00_bresp;
    wire                  m00_bvalid;
    wire                  m00_bready;
    wire [ID_WIDTH-1:0]   m00_arid;
    wire [ADDR_WIDTH-1:0] m00_araddr;
    wire [7:0]            m00_arlen;
    wire [2:0]            m00_arsize;
    wire [1:0]            m00_arburst;
    wire                  m00_arlock;
    wire [3:0]            m00_arcache;
    wire [2:0]            m00_arprot;
    wire [3:0]            m00_arqos;
    wire [3:0]            m00_arregion;
    wire                  m00_arvalid;
    wire                  m00_arready;
    wire [ID_WIDTH-1:0]   m00_rid;
    wire [DATA_WIDTH-1:0] m00_rdata;
    wire [1:0]            m00_rresp;
    wire                  m00_rlast;
    wire                  m00_rvalid;
    wire                  m00_rready;

    // M01: Data RAM
    wire [ID_WIDTH-1:0]   m01_awid;
    wire [ADDR_WIDTH-1:0] m01_awaddr;
    wire [7:0]            m01_awlen;
    wire [2:0]            m01_awsize;
    wire [1:0]            m01_awburst;
    wire                  m01_awlock;
    wire [3:0]            m01_awcache;
    wire [2:0]            m01_awprot;
    wire [3:0]            m01_awqos;
    wire [3:0]            m01_awregion;
    wire                  m01_awvalid;
    wire                  m01_awready;
    wire [DATA_WIDTH-1:0] m01_wdata;
    wire [3:0]            m01_wstrb;
    wire                  m01_wlast;
    wire                  m01_wvalid;
    wire                  m01_wready;
    wire [ID_WIDTH-1:0]   m01_bid;
    wire [1:0]            m01_bresp;
    wire                  m01_bvalid;
    wire                  m01_bready;
    wire [ID_WIDTH-1:0]   m01_arid;
    wire [ADDR_WIDTH-1:0] m01_araddr;
    wire [7:0]            m01_arlen;
    wire [2:0]            m01_arsize;
    wire [1:0]            m01_arburst;
    wire                  m01_arlock;
    wire [3:0]            m01_arcache;
    wire [2:0]            m01_arprot;
    wire [3:0]            m01_arqos;
    wire [3:0]            m01_arregion;
    wire                  m01_arvalid;
    wire                  m01_arready;
    wire [ID_WIDTH-1:0]   m01_rid;
    wire [DATA_WIDTH-1:0] m01_rdata;
    wire [1:0]            m01_rresp;
    wire                  m01_rlast;
    wire                  m01_rvalid;
    wire                  m01_rready;

    // M02: UART
    wire [ID_WIDTH-1:0]   m02_awid;
    wire [ADDR_WIDTH-1:0] m02_awaddr;
    wire [7:0]            m02_awlen;
    wire [2:0]            m02_awsize;
    wire [1:0]            m02_awburst;
    wire                  m02_awlock;
    wire [3:0]            m02_awcache;
    wire [2:0]            m02_awprot;
    wire [3:0]            m02_awqos;
    wire [3:0]            m02_awregion;
    wire                  m02_awvalid;
    wire                  m02_awready;
    wire [DATA_WIDTH-1:0] m02_wdata;
    wire [3:0]            m02_wstrb;
    wire                  m02_wlast;
    wire                  m02_wvalid;
    wire                  m02_wready;
    wire [ID_WIDTH-1:0]   m02_bid;
    wire [1:0]            m02_bresp;
    wire                  m02_bvalid;
    wire                  m02_bready;
    wire [ID_WIDTH-1:0]   m02_arid;
    wire [ADDR_WIDTH-1:0] m02_araddr;
    wire [7:0]            m02_arlen;
    wire [2:0]            m02_arsize;
    wire [1:0]            m02_arburst;
    wire                  m02_arlock;
    wire [3:0]            m02_arcache;
    wire [2:0]            m02_arprot;
    wire [3:0]            m02_arqos;
    wire [3:0]            m02_arregion;
    wire                  m02_arvalid;
    wire                  m02_arready;
    wire [ID_WIDTH-1:0]   m02_rid;
    wire [DATA_WIDTH-1:0] m02_rdata;
    wire [1:0]            m02_rresp;
    wire                  m02_rlast;
    wire                  m02_rvalid;
    wire                  m02_rready;

    // M03: Timer
    wire [ID_WIDTH-1:0]   m03_awid;
    wire [ADDR_WIDTH-1:0] m03_awaddr;
    wire [7:0]            m03_awlen;
    wire [2:0]            m03_awsize;
    wire [1:0]            m03_awburst;
    wire                  m03_awlock;
    wire [3:0]            m03_awcache;
    wire [2:0]            m03_awprot;
    wire [3:0]            m03_awqos;
    wire [3:0]            m03_awregion;
    wire                  m03_awvalid;
    wire                  m03_awready;
    wire [DATA_WIDTH-1:0] m03_wdata;
    wire [3:0]            m03_wstrb;
    wire                  m03_wlast;
    wire                  m03_wvalid;
    wire                  m03_wready;
    wire [ID_WIDTH-1:0]   m03_bid;
    wire [1:0]            m03_bresp;
    wire                  m03_bvalid;
    wire                  m03_bready;
    wire [ID_WIDTH-1:0]   m03_arid;
    wire [ADDR_WIDTH-1:0] m03_araddr;
    wire [7:0]            m03_arlen;
    wire [2:0]            m03_arsize;
    wire [1:0]            m03_arburst;
    wire                  m03_arlock;
    wire [3:0]            m03_arcache;
    wire [2:0]            m03_arprot;
    wire [3:0]            m03_arqos;
    wire [3:0]            m03_arregion;
    wire                  m03_arvalid;
    wire                  m03_arready;
    wire [ID_WIDTH-1:0]   m03_rid;
    wire [DATA_WIDTH-1:0] m03_rdata;
    wire [1:0]            m03_rresp;
    wire                  m03_rlast;
    wire                  m03_rvalid;
    wire                  m03_rready;

    // M04: GPIO
    wire [ID_WIDTH-1:0]   m04_awid;
    wire [ADDR_WIDTH-1:0] m04_awaddr;
    wire [7:0]            m04_awlen;
    wire [2:0]            m04_awsize;
    wire [1:0]            m04_awburst;
    wire                  m04_awlock;
    wire [3:0]            m04_awcache;
    wire [2:0]            m04_awprot;
    wire [3:0]            m04_awqos;
    wire [3:0]            m04_awregion;
    wire                  m04_awvalid;
    wire                  m04_awready;
    wire [DATA_WIDTH-1:0] m04_wdata;
    wire [3:0]            m04_wstrb;
    wire                  m04_wlast;
    wire                  m04_wvalid;
    wire                  m04_wready;
    wire [ID_WIDTH-1:0]   m04_bid;
    wire [1:0]            m04_bresp;
    wire                  m04_bvalid;
    wire                  m04_bready;
    wire [ID_WIDTH-1:0]   m04_arid;
    wire [ADDR_WIDTH-1:0] m04_araddr;
    wire [7:0]            m04_arlen;
    wire [2:0]            m04_arsize;
    wire [1:0]            m04_arburst;
    wire                  m04_arlock;
    wire [3:0]            m04_arcache;
    wire [2:0]            m04_arprot;
    wire [3:0]            m04_arqos;
    wire [3:0]            m04_arregion;
    wire                  m04_arvalid;
    wire                  m04_arready;
    wire [ID_WIDTH-1:0]   m04_rid;
    wire [DATA_WIDTH-1:0] m04_rdata;
    wire [1:0]            m04_rresp;
    wire                  m04_rlast;
    wire                  m04_rvalid;
    wire                  m04_rready;

    // M05: Packet FIFO
    wire [ID_WIDTH-1:0]   m05_awid;
    wire [ADDR_WIDTH-1:0] m05_awaddr;
    wire [7:0]            m05_awlen;
    wire [2:0]            m05_awsize;
    wire [1:0]            m05_awburst;
    wire                  m05_awlock;
    wire [3:0]            m05_awcache;
    wire [2:0]            m05_awprot;
    wire [3:0]            m05_awqos;
    wire [3:0]            m05_awregion;
    wire                  m05_awvalid;
    wire                  m05_awready;
    wire [DATA_WIDTH-1:0] m05_wdata;
    wire [3:0]            m05_wstrb;
    wire                  m05_wlast;
    wire                  m05_wvalid;
    wire                  m05_wready;
    wire [ID_WIDTH-1:0]   m05_bid;
    wire [1:0]            m05_bresp;
    wire                  m05_bvalid;
    wire                  m05_bready;
    wire [ID_WIDTH-1:0]   m05_arid;
    wire [ADDR_WIDTH-1:0] m05_araddr;
    wire [7:0]            m05_arlen;
    wire [2:0]            m05_arsize;
    wire [1:0]            m05_arburst;
    wire                  m05_arlock;
    wire [3:0]            m05_arcache;
    wire [2:0]            m05_arprot;
    wire [3:0]            m05_arqos;
    wire [3:0]            m05_arregion;
    wire                  m05_arvalid;
    wire                  m05_arready;
    wire [ID_WIDTH-1:0]   m05_rid;
    wire [DATA_WIDTH-1:0] m05_rdata;
    wire [1:0]            m05_rresp;
    wire                  m05_rlast;
    wire                  m05_rvalid;
    wire                  m05_rready;

    // M06: CRC-32 Checker
    wire [ID_WIDTH-1:0]   m06_awid;
    wire [ADDR_WIDTH-1:0] m06_awaddr;
    wire [7:0]            m06_awlen;
    wire [2:0]            m06_awsize;
    wire [1:0]            m06_awburst;
    wire                  m06_awlock;
    wire [3:0]            m06_awcache;
    wire [2:0]            m06_awprot;
    wire [3:0]            m06_awqos;
    wire [3:0]            m06_awregion;
    wire                  m06_awvalid;
    wire                  m06_awready;
    wire [DATA_WIDTH-1:0] m06_wdata;
    wire [3:0]            m06_wstrb;
    wire                  m06_wlast;
    wire                  m06_wvalid;
    wire                  m06_wready;
    wire [ID_WIDTH-1:0]   m06_bid;
    wire [1:0]            m06_bresp;
    wire                  m06_bvalid;
    wire                  m06_bready;
    wire [ID_WIDTH-1:0]   m06_arid;
    wire [ADDR_WIDTH-1:0] m06_araddr;
    wire [7:0]            m06_arlen;
    wire [2:0]            m06_arsize;
    wire [1:0]            m06_arburst;
    wire                  m06_arlock;
    wire [3:0]            m06_arcache;
    wire [2:0]            m06_arprot;
    wire [3:0]            m06_arqos;
    wire [3:0]            m06_arregion;
    wire                  m06_arvalid;
    wire                  m06_arready;
    wire [ID_WIDTH-1:0]   m06_rid;
    wire [DATA_WIDTH-1:0] m06_rdata;
    wire [1:0]            m06_rresp;
    wire                  m06_rlast;
    wire                  m06_rvalid;
    wire                  m06_rready;

    // M07: Packet Counter
    wire [ID_WIDTH-1:0]   m07_awid;
    wire [ADDR_WIDTH-1:0] m07_awaddr;
    wire [7:0]            m07_awlen;
    wire [2:0]            m07_awsize;
    wire [1:0]            m07_awburst;
    wire                  m07_awlock;
    wire [3:0]            m07_awcache;
    wire [2:0]            m07_awprot;
    wire [3:0]            m07_awqos;
    wire [3:0]            m07_awregion;
    wire                  m07_awvalid;
    wire                  m07_awready;
    wire [DATA_WIDTH-1:0] m07_wdata;
    wire [3:0]            m07_wstrb;
    wire                  m07_wlast;
    wire                  m07_wvalid;
    wire                  m07_wready;
    wire [ID_WIDTH-1:0]   m07_bid;
    wire [1:0]            m07_bresp;
    wire                  m07_bvalid;
    wire                  m07_bready;
    wire [ID_WIDTH-1:0]   m07_arid;
    wire [ADDR_WIDTH-1:0] m07_araddr;
    wire [7:0]            m07_arlen;
    wire [2:0]            m07_arsize;
    wire [1:0]            m07_arburst;
    wire                  m07_arlock;
    wire [3:0]            m07_arcache;
    wire [2:0]            m07_arprot;
    wire [3:0]            m07_arqos;
    wire [3:0]            m07_arregion;
    wire                  m07_arvalid;
    wire                  m07_arready;
    wire [ID_WIDTH-1:0]   m07_rid;
    wire [DATA_WIDTH-1:0] m07_rdata;
    wire [1:0]            m07_rresp;
    wire                  m07_rlast;
    wire                  m07_rvalid;
    wire                  m07_rready;

    // ------------------------------------------------------------------------
    // Instantiate 3-Master x 8-Slave AXI4 Interconnect
    // ------------------------------------------------------------------------
    axi_interconnect_wrap_3x8 #(
        .DATA_WIDTH(32),
        .ADDR_WIDTH(32),
        .ID_WIDTH(8)
    ) u_interconnect (
        .clk(clk),
        .rst(rst),

        // S00: IFU
        .s00_axi_awid(8'd0), .s00_axi_awaddr(32'd0), .s00_axi_awlen(8'd0),
        .s00_axi_awsize(3'd0), .s00_axi_awburst(2'd0), .s00_axi_awlock(1'b0),
        .s00_axi_awcache(4'd0), .s00_axi_awprot(3'd0), .s00_axi_awqos(4'd0),
        .s00_axi_awuser(1'b0), .s00_axi_awvalid(1'b0), .s00_axi_awready(),
        .s00_axi_wdata(32'd0), .s00_axi_wstrb(4'd0), .s00_axi_wlast(1'b0),
        .s00_axi_wuser(1'b0), .s00_axi_wvalid(1'b0), .s00_axi_wready(),
        .s00_axi_bid(), .s00_axi_bresp(), .s00_axi_buser(), .s00_axi_bvalid(), .s00_axi_bready(1'b0),
        .s00_axi_arid(s00_axi_arid), .s00_axi_araddr(s00_axi_araddr), .s00_axi_arlen(s00_axi_arlen),
        .s00_axi_arsize(s00_axi_arsize), .s00_axi_arburst(s00_axi_arburst), .s00_axi_arlock(s00_axi_arlock),
        .s00_axi_arcache(s00_axi_arcache), .s00_axi_arprot(s00_axi_arprot), .s00_axi_arqos(s00_axi_arqos),
        .s00_axi_aruser(1'b0), .s00_axi_arvalid(s00_axi_arvalid), .s00_axi_arready(s00_axi_arready),
        .s00_axi_rid(s00_axi_rid), .s00_axi_rdata(s00_axi_rdata), .s00_axi_rresp(s00_axi_rresp),
        .s00_axi_rlast(s00_axi_rlast), .s00_axi_ruser(), .s00_axi_rvalid(s00_axi_rvalid),
        .s00_axi_rready(s00_axi_rready),

        // S01: LSU
        .s01_axi_awid(s01_axi_awid), .s01_axi_awaddr(s01_axi_awaddr), .s01_axi_awlen(s01_axi_awlen),
        .s01_axi_awsize(s01_axi_awsize), .s01_axi_awburst(s01_axi_awburst), .s01_axi_awlock(s01_axi_awlock),
        .s01_axi_awcache(s01_axi_awcache), .s01_axi_awprot(s01_axi_awprot), .s01_axi_awqos(s01_axi_awqos),
        .s01_axi_awuser(1'b0), .s01_axi_awvalid(s01_axi_awvalid), .s01_axi_awready(s01_axi_awready),
        .s01_axi_wdata(s01_axi_wdata), .s01_axi_wstrb(s01_axi_wstrb), .s01_axi_wlast(s01_axi_wlast),
        .s01_axi_wuser(1'b0), .s01_axi_wvalid(s01_axi_wvalid), .s01_axi_wready(s01_axi_wready),
        .s01_axi_bid(s01_axi_bid), .s01_axi_bresp(s01_axi_bresp), .s01_axi_buser(),
        .s01_axi_bvalid(s01_axi_bvalid), .s01_axi_bready(s01_axi_bready),
        .s01_axi_arid(s01_axi_arid), .s01_axi_araddr(s01_axi_araddr), .s01_axi_arlen(s01_axi_arlen),
        .s01_axi_arsize(s01_axi_arsize), .s01_axi_arburst(s01_axi_arburst), .s01_axi_arlock(s01_axi_arlock),
        .s01_axi_arcache(s01_axi_arcache), .s01_axi_arprot(s01_axi_arprot), .s01_axi_arqos(s01_axi_arqos),
        .s01_axi_aruser(1'b0), .s01_axi_arvalid(s01_axi_arvalid), .s01_axi_arready(s01_axi_arready),
        .s01_axi_rid(s01_axi_rid), .s01_axi_rdata(s01_axi_rdata), .s01_axi_rresp(s01_axi_rresp),
        .s01_axi_rlast(s01_axi_rlast), .s01_axi_ruser(), .s01_axi_rvalid(s01_axi_rvalid),
        .s01_axi_rready(s01_axi_rready),

        // S02: System Bus (Idle)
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

        // M00 (Instruction Memory @ 0x0000_0000)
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

        // M01 (Data Memory @ 0x0001_0000)
        .m01_axi_awid(m01_awid), .m01_axi_awaddr(m01_awaddr), .m01_axi_awlen(m01_awlen),
        .m01_axi_awsize(m01_awsize), .m01_axi_awburst(m01_awburst), .m01_axi_awlock(m01_awlock),
        .m01_axi_awcache(m01_awcache), .m01_axi_awprot(m01_awprot), .m01_axi_awqos(m01_awqos),
        .m01_axi_awregion(m01_awregion), .m01_axi_awuser(), .m01_axi_awvalid(m01_awvalid), .m01_axi_awready(m01_awready),
        .m01_axi_wdata(m01_wdata), .m01_axi_wstrb(m01_wstrb), .m01_axi_wlast(m01_wlast), .m01_axi_wuser(),
        .m01_axi_wvalid(m01_wvalid), .m01_axi_wready(m01_wready), .m01_axi_bid(m01_bid), .m01_axi_bresp(m01_bresp),
        .m01_axi_buser(), .m01_axi_bvalid(m01_bvalid), .m01_axi_bready(m01_bready),
        .m01_axi_arid(m01_arid), .m01_axi_araddr(m01_araddr), .m01_axi_arlen(m01_arlen), .m01_axi_arsize(m01_arsize),
        .m01_axi_arburst(m01_arburst), .m01_axi_arlock(m01_arlock), .m01_axi_arcache(m01_arcache), .m01_axi_arprot(m01_arprot),
        .m01_axi_arqos(m01_arqos), .m01_axi_arregion(m01_arregion), .m01_axi_aruser(), .m01_axi_arvalid(m01_arvalid),
        .m01_axi_arready(m01_arready), .m01_axi_rid(m01_rid), .m01_axi_rdata(m01_rdata), .m01_axi_rresp(m01_rresp),
        .m01_axi_rlast(m01_rlast), .m01_axi_ruser(), .m01_axi_rvalid(m01_rvalid), .m01_axi_rready(m01_rready),

        // M02 (UART @ 0x0002_0000)
        .m02_axi_awid(m02_awid), .m02_axi_awaddr(m02_awaddr), .m02_axi_awlen(m02_awlen),
        .m02_axi_awsize(m02_awsize), .m02_axi_awburst(m02_awburst), .m02_axi_awlock(m02_awlock),
        .m02_axi_awcache(m02_awcache), .m02_axi_awprot(m02_awprot), .m02_axi_awqos(m02_awqos),
        .m02_axi_awregion(m02_awregion), .m02_axi_awuser(), .m02_axi_awvalid(m02_awvalid), .m02_axi_awready(m02_awready),
        .m02_axi_wdata(m02_wdata), .m02_axi_wstrb(m02_wstrb), .m02_axi_wlast(m02_wlast), .m02_axi_wuser(),
        .m02_axi_wvalid(m02_wvalid), .m02_axi_wready(m02_wready), .m02_axi_bid(m02_bid), .m02_axi_bresp(m02_bresp),
        .m02_axi_buser(), .m02_axi_bvalid(m02_bvalid), .m02_axi_bready(m02_bready),
        .m02_axi_arid(m02_arid), .m02_axi_araddr(m02_araddr), .m02_axi_arlen(m02_arlen), .m02_axi_arsize(m02_arsize),
        .m02_axi_arburst(m02_arburst), .m02_axi_arlock(m02_arlock), .m02_axi_arcache(m02_arcache), .m02_axi_arprot(m02_arprot),
        .m02_axi_arqos(m02_arqos), .m02_axi_arregion(m02_arregion), .m02_axi_aruser(), .m02_axi_arvalid(m02_arvalid),
        .m02_axi_arready(m02_arready), .m02_axi_rid(m02_rid), .m02_axi_rdata(m02_rdata), .m02_axi_rresp(m02_rresp),
        .m02_axi_rlast(m02_rlast), .m02_axi_ruser(), .m02_axi_rvalid(m02_rvalid), .m02_axi_rready(m02_rready),

        // M03 (Timer @ 0x0002_1000)
        .m03_axi_awid(m03_awid), .m03_axi_awaddr(m03_awaddr), .m03_axi_awlen(m03_awlen),
        .m03_axi_awsize(m03_awsize), .m03_axi_awburst(m03_awburst), .m03_axi_awlock(m03_awlock),
        .m03_axi_awcache(m03_awcache), .m03_axi_awprot(m03_awprot), .m03_axi_awqos(m03_awqos),
        .m03_axi_awregion(m03_awregion), .m03_axi_awuser(), .m03_axi_awvalid(m03_awvalid), .m03_axi_awready(m03_awready),
        .m03_axi_wdata(m03_wdata), .m03_axi_wstrb(m03_wstrb), .m03_axi_wlast(m03_wlast), .m03_axi_wuser(),
        .m03_axi_wvalid(m03_wvalid), .m03_axi_wready(m03_wready), .m03_axi_bid(m03_bid), .m03_axi_bresp(m03_bresp),
        .m03_axi_buser(), .m03_axi_bvalid(m03_bvalid), .m03_axi_bready(m03_bready),
        .m03_axi_arid(m03_arid), .m03_axi_araddr(m03_araddr), .m03_axi_arlen(m03_arlen), .m03_axi_arsize(m03_arsize),
        .m03_axi_arburst(m03_arburst), .m03_axi_arlock(m03_arlock), .m03_axi_arcache(m03_arcache), .m03_axi_arprot(m03_arprot),
        .m03_axi_arqos(m03_arqos), .m03_axi_arregion(m03_arregion), .m03_axi_aruser(), .m03_axi_arvalid(m03_arvalid),
        .m03_axi_arready(m03_arready), .m03_axi_rid(m03_rid), .m03_axi_rdata(m03_rdata), .m03_axi_rresp(m03_rresp),
        .m03_axi_rlast(m03_rlast), .m03_axi_ruser(), .m03_axi_rvalid(m03_rvalid), .m03_axi_rready(m03_rready),

        // M04 (GPIO @ 0x0002_2000)
        .m04_axi_awid(m04_awid), .m04_axi_awaddr(m04_awaddr), .m04_axi_awlen(m04_awlen),
        .m04_axi_awsize(m04_awsize), .m04_axi_awburst(m04_awburst), .m04_axi_awlock(m04_awlock),
        .m04_axi_awcache(m04_awcache), .m04_axi_awprot(m04_awprot), .m04_axi_awqos(m04_awqos),
        .m04_axi_awregion(m04_awregion), .m04_axi_awuser(), .m04_axi_awvalid(m04_awvalid), .m04_axi_awready(m04_awready),
        .m04_axi_wdata(m04_wdata), .m04_axi_wstrb(m04_wstrb), .m04_axi_wlast(m04_wlast), .m04_axi_wuser(),
        .m04_axi_wvalid(m04_wvalid), .m04_axi_wready(m04_wready), .m04_axi_bid(m04_bid), .m04_axi_bresp(m04_bresp),
        .m04_axi_buser(), .m04_axi_bvalid(m04_bvalid), .m04_axi_bready(m04_bready),
        .m04_axi_arid(m04_arid), .m04_axi_araddr(m04_araddr), .m04_axi_arlen(m04_arlen), .m04_axi_arsize(m04_arsize),
        .m04_axi_arburst(m04_arburst), .m04_axi_arlock(m04_arlock), .m04_axi_arcache(m04_arcache), .m04_axi_arprot(m04_arprot),
        .m04_axi_arqos(m04_arqos), .m04_axi_arregion(m04_arregion), .m04_axi_aruser(), .m04_axi_arvalid(m04_arvalid),
        .m04_axi_arready(m04_arready), .m04_axi_rid(m04_rid), .m04_axi_rdata(m04_rdata), .m04_axi_rresp(m04_rresp),
        .m04_axi_rlast(m04_rlast), .m04_axi_ruser(), .m04_axi_rvalid(m04_rvalid), .m04_axi_rready(m04_rready),

        // M05 (Packet FIFO @ 0x0002_3000)
        .m05_axi_awid(m05_awid), .m05_axi_awaddr(m05_awaddr), .m05_axi_awlen(m05_awlen),
        .m05_axi_awsize(m05_awsize), .m05_axi_awburst(m05_awburst), .m05_axi_awlock(m05_awlock),
        .m05_axi_awcache(m05_awcache), .m05_axi_awprot(m05_awprot), .m05_axi_awqos(m05_awqos),
        .m05_axi_awregion(m05_awregion), .m05_axi_awuser(), .m05_axi_awvalid(m05_awvalid), .m05_axi_awready(m05_awready),
        .m05_axi_wdata(m05_wdata), .m05_axi_wstrb(m05_wstrb), .m05_axi_wlast(m05_wlast), .m05_axi_wuser(),
        .m05_axi_wvalid(m05_wvalid), .m05_axi_wready(m05_wready), .m05_axi_bid(m05_bid), .m05_axi_bresp(m05_bresp),
        .m05_axi_buser(), .m05_axi_bvalid(m05_bvalid), .m05_axi_bready(m05_bready),
        .m05_axi_arid(m05_arid), .m05_axi_araddr(m05_araddr), .m05_axi_arlen(m05_arlen), .m05_axi_arsize(m05_arsize),
        .m05_axi_arburst(m05_arburst), .m05_axi_arlock(m05_arlock), .m05_axi_arcache(m05_arcache), .m05_axi_arprot(m05_arprot),
        .m05_axi_arqos(m05_arqos), .m05_axi_arregion(m05_arregion), .m05_axi_aruser(), .m05_axi_arvalid(m05_arvalid),
        .m05_axi_arready(m05_arready), .m05_axi_rid(m05_rid), .m05_axi_rdata(m05_rdata), .m05_axi_rresp(m05_rresp),
        .m05_axi_rlast(m05_rlast), .m05_axi_ruser(), .m05_axi_rvalid(m05_rvalid), .m05_axi_rready(m05_rready),

        // M06 (CRC-32 Checker @ 0x0002_4000)
        .m06_axi_awid(m06_awid), .m06_axi_awaddr(m06_awaddr), .m06_axi_awlen(m06_awlen),
        .m06_axi_awsize(m06_awsize), .m06_axi_awburst(m06_awburst), .m06_axi_awlock(m06_awlock),
        .m06_axi_awcache(m06_awcache), .m06_axi_awprot(m06_awprot), .m06_axi_awqos(m06_awqos),
        .m06_axi_awregion(m06_awregion), .m06_axi_awuser(), .m06_axi_awvalid(m06_awvalid), .m06_axi_awready(m06_awready),
        .m06_axi_wdata(m06_wdata), .m06_axi_wstrb(m06_wstrb), .m06_axi_wlast(m06_wlast), .m06_axi_wuser(),
        .m06_axi_wvalid(m06_wvalid), .m06_axi_wready(m06_wready), .m06_axi_bid(m06_bid), .m06_axi_bresp(m06_bresp),
        .m06_axi_buser(), .m06_axi_bvalid(m06_bvalid), .m06_axi_bready(m06_bready),
        .m06_axi_arid(m06_arid), .m06_axi_araddr(m06_araddr), .m06_axi_arlen(m06_arlen), .m06_axi_arsize(m06_arsize),
        .m06_axi_arburst(m06_arburst), .m06_axi_arlock(m06_arlock), .m06_axi_arcache(m06_arcache), .m06_axi_arprot(m06_arprot),
        .m06_axi_arqos(m06_arqos), .m06_axi_arregion(m06_arregion), .m06_axi_aruser(), .m06_axi_arvalid(m06_arvalid),
        .m06_axi_arready(m06_arready), .m06_axi_rid(m06_rid), .m06_axi_rdata(m06_rdata), .m06_axi_rresp(m06_rresp),
        .m06_axi_rlast(m06_rlast), .m06_axi_ruser(), .m06_axi_rvalid(m06_rvalid), .m06_axi_rready(m06_rready),

        // M07 (Packet Counter @ 0x0002_5000)
        .m07_axi_awid(m07_awid), .m07_axi_awaddr(m07_awaddr), .m07_axi_awlen(m07_awlen),
        .m07_axi_awsize(m07_awsize), .m07_axi_awburst(m07_awburst), .m07_axi_awlock(m07_awlock),
        .m07_axi_awcache(m07_awcache), .m07_axi_awprot(m07_awprot), .m07_axi_awqos(m07_awqos),
        .m07_axi_awregion(m07_awregion), .m07_axi_awuser(), .m07_axi_awvalid(m07_awvalid), .m07_axi_awready(m07_awready),
        .m07_axi_wdata(m07_wdata), .m07_axi_wstrb(m07_wstrb), .m07_axi_wlast(m07_wlast), .m07_axi_wuser(),
        .m07_axi_wvalid(m07_wvalid), .m07_axi_wready(m07_wready), .m07_axi_bid(m07_bid), .m07_axi_bresp(m07_bresp),
        .m07_axi_buser(), .m07_axi_bvalid(m07_bvalid), .m07_axi_bready(m07_bready),
        .m07_axi_arid(m07_arid), .m07_axi_araddr(m07_araddr), .m07_axi_arlen(m07_arlen), .m07_axi_arsize(m07_arsize),
        .m07_axi_arburst(m07_arburst), .m07_axi_arlock(m07_arlock), .m07_axi_arcache(m07_arcache), .m07_axi_arprot(m07_arprot),
        .m07_axi_arqos(m07_arqos), .m07_axi_arregion(m07_arregion), .m07_axi_aruser(), .m07_axi_arvalid(m07_arvalid),
        .m07_axi_arready(m07_arready), .m07_axi_rid(m07_rid), .m07_axi_rdata(m07_rdata), .m07_axi_rresp(m07_rresp),
        .m07_axi_rlast(m07_rlast), .m07_axi_ruser(), .m07_axi_rvalid(m07_rvalid), .m07_axi_rready(m07_rready)
    );

    // ------------------------------------------------------------------------
    // M00: 64KB Instruction RAM (axi_ram)
    // ------------------------------------------------------------------------
    axi_ram #(
        .DATA_WIDTH    (DATA_WIDTH),
        .ADDR_WIDTH    (ADDR_WIDTH),
        .ID_WIDTH      (ID_WIDTH),
        .MEM_ADDR_BITS (16), // 64 KB = 2^16
        .INIT_HEX_FILE (INIT_INSTR_HEX_FILE)
    ) u_instr_ram (
        .clk           (clk),
        .rst           (rst),

        .s_axi_awid    (m00_awid),
        .s_axi_awaddr  (m00_awaddr),
        .s_axi_awlen   (m00_awlen),
        .s_axi_awsize  (m00_awsize),
        .s_axi_awburst (m00_awburst),
        .s_axi_awlock  (m00_awlock),
        .s_axi_awcache (m00_awcache),
        .s_axi_awprot  (m00_awprot),
        .s_axi_awqos   (m00_awqos),
        .s_axi_awregion(m00_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m00_awvalid),
        .s_axi_awready (m00_awready),

        .s_axi_wdata   (m00_wdata),
        .s_axi_wstrb   (m00_wstrb),
        .s_axi_wlast   (m00_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m00_wvalid),
        .s_axi_wready  (m00_wready),

        .s_axi_bid     (m00_bid),
        .s_axi_bresp   (m00_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m00_bvalid),
        .s_axi_bready  (m00_bready),

        .s_axi_arid    (m00_arid),
        .s_axi_araddr  (m00_araddr),
        .s_axi_arlen   (m00_arlen),
        .s_axi_arsize  (m00_arsize),
        .s_axi_arburst (m00_arburst),
        .s_axi_arlock  (m00_arlock),
        .s_axi_arcache (m00_arcache),
        .s_axi_arprot  (m00_arprot),
        .s_axi_arqos   (m00_arqos),
        .s_axi_arregion(m00_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m00_arvalid),
        .s_axi_arready (m00_arready),

        .s_axi_rid     (m00_rid),
        .s_axi_rdata   (m00_rdata),
        .s_axi_rresp   (m00_rresp),
        .s_axi_rlast   (m00_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m00_rvalid),
        .s_axi_rready  (m00_rready)
    );

    // ------------------------------------------------------------------------
    // M01: 64KB Data RAM (axi_ram)
    // ------------------------------------------------------------------------
    axi_ram #(
        .DATA_WIDTH    (DATA_WIDTH),
        .ADDR_WIDTH    (ADDR_WIDTH),
        .ID_WIDTH      (ID_WIDTH),
        .MEM_ADDR_BITS (16), // 64 KB = 2^16
        .INIT_HEX_FILE (INIT_DATA_HEX_FILE)
    ) u_data_ram (
        .clk           (clk),
        .rst           (rst),

        .s_axi_awid    (m01_awid),
        .s_axi_awaddr  (m01_awaddr),
        .s_axi_awlen   (m01_awlen),
        .s_axi_awsize  (m01_awsize),
        .s_axi_awburst (m01_awburst),
        .s_axi_awlock  (m01_awlock),
        .s_axi_awcache (m01_awcache),
        .s_axi_awprot  (m01_awprot),
        .s_axi_awqos   (m01_awqos),
        .s_axi_awregion(m01_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m01_awvalid),
        .s_axi_awready (m01_awready),

        .s_axi_wdata   (m01_wdata),
        .s_axi_wstrb   (m01_wstrb),
        .s_axi_wlast   (m01_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m01_wvalid),
        .s_axi_wready  (m01_wready),

        .s_axi_bid     (m01_bid),
        .s_axi_bresp   (m01_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m01_bvalid),
        .s_axi_bready  (m01_bready),

        .s_axi_arid    (m01_arid),
        .s_axi_araddr  (m01_araddr),
        .s_axi_arlen   (m01_arlen),
        .s_axi_arsize  (m01_arsize),
        .s_axi_arburst (m01_arburst),
        .s_axi_arlock  (m01_arlock),
        .s_axi_arcache (m01_arcache),
        .s_axi_arprot  (m01_arprot),
        .s_axi_arqos   (m01_arqos),
        .s_axi_arregion(m01_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m01_arvalid),
        .s_axi_arready (m01_arready),

        .s_axi_rid     (m01_rid),
        .s_axi_rdata   (m01_rdata),
        .s_axi_rresp   (m01_rresp),
        .s_axi_rlast   (m01_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m01_rvalid),
        .s_axi_rready  (m01_rready)
    );

    // ------------------------------------------------------------------------
    // M02: UART IP (axi_uart_top via axi4_to_axi4lite_uart_adapter)
    // ------------------------------------------------------------------------
    wire        uart_awvalid_i, uart_awready_o;
    wire [11:0] uart_awid_i;
    wire [4:0]  uart_awaddr_i;
    wire        uart_wvalid_i, uart_wready_o;
    wire [31:0] uart_wdata_i;
    wire [3:0]  uart_wstrb_i;
    wire [11:0] uart_bid_o;
    wire [1:0]  uart_bresp_o;
    wire        uart_bvalid_o, uart_bready_i;
    wire        uart_arvalid_i, uart_arready_o;
    wire [11:0] uart_arid_i;
    wire [4:0]  uart_araddr_i;
    wire [11:0] uart_rid_o;
    wire [31:0] uart_rdata_o;
    wire [1:0]  uart_rresp_o;
    wire        uart_rvalid_o, uart_rready_i;

    axi4_to_axi4lite_uart_adapter #(
        .ADDR_WIDTH(32),
        .DATA_WIDTH(32),
        .S_ID_WIDTH(8)
    ) u_uart_adapter (
        .clk               (clk),
        .rst               (rst),

        .s_axi_awid        (m02_awid),
        .s_axi_awaddr      (m02_awaddr),
        .s_axi_awlen       (m02_awlen),
        .s_axi_awsize      (m02_awsize),
        .s_axi_awburst     (m02_awburst),
        .s_axi_awlock      (m02_awlock),
        .s_axi_awcache     (m02_awcache),
        .s_axi_awprot      (m02_awprot),
        .s_axi_awqos       (m02_awqos),
        .s_axi_awregion    (m02_awregion),
        .s_axi_awvalid     (m02_awvalid),
        .s_axi_awready     (m02_awready),

        .s_axi_wdata       (m02_wdata),
        .s_axi_wstrb       (m02_wstrb),
        .s_axi_wlast       (m02_wlast),
        .s_axi_wvalid      (m02_wvalid),
        .s_axi_wready      (m02_wready),

        .s_axi_bid         (m02_bid),
        .s_axi_bresp       (m02_bresp),
        .s_axi_bvalid      (m02_bvalid),
        .s_axi_bready      (m02_bready),

        .s_axi_arid        (m02_arid),
        .s_axi_araddr      (m02_araddr),
        .s_axi_arlen       (m02_arlen),
        .s_axi_arsize      (m02_arsize),
        .s_axi_arburst     (m02_arburst),
        .s_axi_arlock      (m02_arlock),
        .s_axi_arcache     (m02_arcache),
        .s_axi_arprot      (m02_arprot),
        .s_axi_arqos       (m02_arqos),
        .s_axi_arregion    (m02_arregion),
        .s_axi_arvalid     (m02_arvalid),
        .s_axi_arready     (m02_arready),

        .s_axi_rid         (m02_rid),
        .s_axi_rdata       (m02_rdata),
        .s_axi_rresp       (m02_rresp),
        .s_axi_rlast       (m02_rlast),
        .s_axi_rvalid      (m02_rvalid),
        .s_axi_rready      (m02_rready),

        .axi_uart_arvalid_i(uart_arvalid_i),
        .axi_uart_arready_o(uart_arready_o),
        .axi_uart_arid_i   (uart_arid_i),
        .axi_uart_araddr_i (uart_araddr_i),
        .axi_uart_rid_o    (uart_rid_o),
        .axi_uart_rdata_o  (uart_rdata_o),
        .axi_uart_rresp_o  (uart_rresp_o),
        .axi_uart_rvalid_o (uart_rvalid_o),
        .axi_uart_rready_i (uart_rready_i),

        .axi_uart_awvalid_i(uart_awvalid_i),
        .axi_uart_awready_o(uart_awready_o),
        .axi_uart_awid_i   (uart_awid_i),
        .axi_uart_awaddr_i (uart_awaddr_i),
        .axi_uart_wvalid_i (uart_wvalid_i),
        .axi_uart_wready_o (uart_wready_o),
        .axi_uart_wdata_i  (uart_wdata_i),
        .axi_uart_wstrb_i  (uart_wstrb_i),
        .axi_uart_bid_o    (uart_bid_o),
        .axi_uart_bresp_o  (uart_bresp_o),
        .axi_uart_bvalid_o (uart_bvalid_o),
        .axi_uart_bready_i (uart_bready_i)
    );

    axi_uart_top u_uart (
        .fixed_clk_i       (clk),
        .axi_aclk_i        (clk),
        .axi_aresetn_i     (rst_n),

        .axi_arid_i        (uart_arid_i),
        .axi_araddr_i      (uart_araddr_i),
        .axi_arvalid_i     (uart_arvalid_i),
        .axi_arready_o     (uart_arready_o),
        .axi_rid_o         (uart_rid_o),
        .axi_rdata_o       (uart_rdata_o),
        .axi_rresp_o       (uart_rresp_o),
        .axi_rvalid_o      (uart_rvalid_o),
        .axi_rready_i      (uart_rready_i),

        .axi_awid_i        (uart_awid_i),
        .axi_awaddr_i      (uart_awaddr_i),
        .axi_awvalid_i     (uart_awvalid_i),
        .axi_awready_o     (uart_awready_o),
        .axi_wdata_i       (uart_wdata_i),
        .axi_wstrb_i       (uart_wstrb_i),
        .axi_wvalid_i      (uart_wvalid_i),
        .axi_wready_o      (uart_wready_o),
        .axi_bid_o         (uart_bid_o),
        .axi_bresp_o       (uart_bresp_o),
        .axi_bvalid_o      (uart_bvalid_o),
        .axi_bready_i      (uart_bready_i),

        .read_interrupt_o  (uart_irq_sig),
        .uart_tx_o         (uart_tx_o),
        .uart_rx_i         (uart_rx_i)
    );

    // ------------------------------------------------------------------------
    // M03: 32-bit Timer IP (timer_top)
    // ------------------------------------------------------------------------
    timer_top #(
        .DATA_WIDTH    (DATA_WIDTH),
        .ADDR_WIDTH    (ADDR_WIDTH),
        .ID_WIDTH      (ID_WIDTH)
    ) u_timer (
        .clk           (clk),
        .rst           (rst),
        .rst_n         (rst_n),

        .s_axi_awid    (m03_awid),
        .s_axi_awaddr  (m03_awaddr),
        .s_axi_awlen   (m03_awlen),
        .s_axi_awsize  (m03_awsize),
        .s_axi_awburst (m03_awburst),
        .s_axi_awlock  (m03_awlock),
        .s_axi_awcache (m03_awcache),
        .s_axi_awprot  (m03_awprot),
        .s_axi_awqos   (m03_awqos),
        .s_axi_awregion(m03_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m03_awvalid),
        .s_axi_awready (m03_awready),

        .s_axi_wdata   (m03_wdata),
        .s_axi_wstrb   (m03_wstrb),
        .s_axi_wlast   (m03_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m03_wvalid),
        .s_axi_wready  (m03_wready),

        .s_axi_bid     (m03_bid),
        .s_axi_bresp   (m03_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m03_bvalid),
        .s_axi_bready  (m03_bready),

        .s_axi_arid    (m03_arid),
        .s_axi_araddr  (m03_araddr),
        .s_axi_arlen   (m03_arlen),
        .s_axi_arsize  (m03_arsize),
        .s_axi_arburst (m03_arburst),
        .s_axi_arlock  (m03_arlock),
        .s_axi_arcache (m03_arcache),
        .s_axi_arprot  (m03_arprot),
        .s_axi_arqos   (m03_arqos),
        .s_axi_arregion(m03_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m03_arvalid),
        .s_axi_arready (m03_arready),

        .s_axi_rid     (m03_rid),
        .s_axi_rdata   (m03_rdata),
        .s_axi_rresp   (m03_rresp),
        .s_axi_rlast   (m03_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m03_rvalid),
        .s_axi_rready  (m03_rready),

        .timer_irq_o   (timer_irq_o),
        .timer_match_o (timer_match_o),
        .timer_pwm_o   (timer_pwm_o)
    );

    // ------------------------------------------------------------------------
    // M04: 32-bit GPIO IP (gpio_top)
    // ------------------------------------------------------------------------
    gpio_top #(
        .DATA_WIDTH    (DATA_WIDTH),
        .ADDR_WIDTH    (ADDR_WIDTH),
        .ID_WIDTH      (ID_WIDTH),
        .GPIO_WIDTH    (32)
    ) u_gpio (
        .clk           (clk),
        .rst           (rst),
        .rst_n         (rst_n),

        .s_axi_awid    (m04_awid),
        .s_axi_awaddr  (m04_awaddr),
        .s_axi_awlen   (m04_awlen),
        .s_axi_awsize  (m04_awsize),
        .s_axi_awburst (m04_awburst),
        .s_axi_awlock  (m04_awlock),
        .s_axi_awcache (m04_awcache),
        .s_axi_awprot  (m04_awprot),
        .s_axi_awqos   (m04_awqos),
        .s_axi_awregion(m04_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m04_awvalid),
        .s_axi_awready (m04_awready),

        .s_axi_wdata   (m04_wdata),
        .s_axi_wstrb   (m04_wstrb),
        .s_axi_wlast   (m04_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m04_wvalid),
        .s_axi_wready  (m04_wready),

        .s_axi_bid     (m04_bid),
        .s_axi_bresp   (m04_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m04_bvalid),
        .s_axi_bready  (m04_bready),

        .s_axi_arid    (m04_arid),
        .s_axi_araddr  (m04_araddr),
        .s_axi_arlen   (m04_arlen),
        .s_axi_arsize  (m04_arsize),
        .s_axi_arburst (m04_arburst),
        .s_axi_arlock  (m04_arlock),
        .s_axi_arcache (m04_arcache),
        .s_axi_arprot  (m04_arprot),
        .s_axi_arqos   (m04_arqos),
        .s_axi_arregion(m04_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m04_arvalid),
        .s_axi_arready (m04_arready),

        .s_axi_rid     (m04_rid),
        .s_axi_rdata   (m04_rdata),
        .s_axi_rresp   (m04_rresp),
        .s_axi_rlast   (m04_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m04_rvalid),
        .s_axi_rready  (m04_rready),

        .gpio_i        (gpio_i),
        .gpio_o        (gpio_o),
        .gpio_oe       (gpio_dir_o),
        .gpio_irq_o    (gpio_irq_sig)
    );

    // ------------------------------------------------------------------------
    // M05: Packet FIFO Subsystem (packet_fifo_top via generic adapter)
    // ------------------------------------------------------------------------
    wire [31:0] fifo_axil_awaddr;
    wire [2:0]  fifo_axil_awprot;
    wire        fifo_axil_awvalid;
    wire        fifo_axil_awready;
    wire [31:0] fifo_axil_wdata;
    wire [3:0]  fifo_axil_wstrb;
    wire        fifo_axil_wvalid;
    wire        fifo_axil_wready;
    wire [1:0]  fifo_axil_bresp;
    wire        fifo_axil_bvalid;
    wire        fifo_axil_bready;
    wire [31:0] fifo_axil_araddr;
    wire [2:0]  fifo_axil_arprot;
    wire        fifo_axil_arvalid;
    wire        fifo_axil_arready;
    wire [31:0] fifo_axil_rdata;
    wire [1:0]  fifo_axil_rresp;
    wire        fifo_axil_rvalid;
    wire        fifo_axil_rready;

    axi4_to_axi4lite_generic_adapter #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .ID_WIDTH  (ID_WIDTH)
    ) u_fifo_adapter (
        .clk           (clk),
        .rst           (rst),

        .s_axi_awid    (m05_awid),
        .s_axi_awaddr  (m05_awaddr),
        .s_axi_awlen   (m05_awlen),
        .s_axi_awsize  (m05_awsize),
        .s_axi_awburst (m05_awburst),
        .s_axi_awlock  (m05_awlock),
        .s_axi_awcache (m05_awcache),
        .s_axi_awprot  (m05_awprot),
        .s_axi_awqos   (m05_awqos),
        .s_axi_awregion(m05_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m05_awvalid),
        .s_axi_awready (m05_awready),

        .s_axi_wdata   (m05_wdata),
        .s_axi_wstrb   (m05_wstrb),
        .s_axi_wlast   (m05_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m05_wvalid),
        .s_axi_wready  (m05_wready),

        .s_axi_bid     (m05_bid),
        .s_axi_bresp   (m05_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m05_bvalid),
        .s_axi_bready  (m05_bready),

        .s_axi_arid    (m05_arid),
        .s_axi_araddr  (m05_araddr),
        .s_axi_arlen   (m05_arlen),
        .s_axi_arsize  (m05_arsize),
        .s_axi_arburst (m05_arburst),
        .s_axi_arlock  (m05_arlock),
        .s_axi_arcache (m05_arcache),
        .s_axi_arprot  (m05_arprot),
        .s_axi_arqos   (m05_arqos),
        .s_axi_arregion(m05_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m05_arvalid),
        .s_axi_arready (m05_arready),

        .s_axi_rid     (m05_rid),
        .s_axi_rdata   (m05_rdata),
        .s_axi_rresp   (m05_rresp),
        .s_axi_rlast   (m05_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m05_rvalid),
        .s_axi_rready  (m05_rready),

        // AXI4-Lite downstream
        .m_axil_awaddr (fifo_axil_awaddr),
        .m_axil_awprot (fifo_axil_awprot),
        .m_axil_awvalid(fifo_axil_awvalid),
        .m_axil_awready(fifo_axil_awready),
        .m_axil_wdata  (fifo_axil_wdata),
        .m_axil_wstrb  (fifo_axil_wstrb),
        .m_axil_wvalid (fifo_axil_wvalid),
        .m_axil_wready (fifo_axil_wready),
        .m_axil_bresp  (fifo_axil_bresp),
        .m_axil_bvalid (fifo_axil_bvalid),
        .m_axil_bready (fifo_axil_bready),
        .m_axil_araddr (fifo_axil_araddr),
        .m_axil_arprot (fifo_axil_arprot),
        .m_axil_arvalid(fifo_axil_arvalid),
        .m_axil_arready(fifo_axil_arready),
        .m_axil_rdata  (fifo_axil_rdata),
        .m_axil_rresp  (fifo_axil_rresp),
        .m_axil_rvalid (fifo_axil_rvalid),
        .m_axil_rready (fifo_axil_rready)
    );

    // FIFO Streaming datapath wires
    wire [31:0] fifo_s_axis_tdata;
    wire [3:0]  fifo_s_axis_tkeep;
    wire        fifo_s_axis_tlast;
    wire        fifo_s_axis_tvalid;
    wire        fifo_s_axis_tready;

    wire [31:0] fifo_m_axis_tdata;
    wire [3:0]  fifo_m_axis_tkeep;
    wire        fifo_m_axis_tlast;
    wire        fifo_m_axis_tvalid;
    wire        fifo_m_axis_tready;

    packet_fifo_top #(
        .AXI_DATA_WIDTH(32),
        .AXI_ADDR_WIDTH(32),
        .FIFO_DEPTH    (16)
    ) u_packet_fifo (
        .aclk          (clk),
        .aresetn       (rst_n),
        .wr_clk        (clk),
        .wr_rst_n      (rst_n),

        .s_axi_awaddr  (fifo_axil_awaddr),
        .s_axi_awprot  (fifo_axil_awprot),
        .s_axi_awvalid (fifo_axil_awvalid),
        .s_axi_awready (fifo_axil_awready),
        .s_axi_wdata   (fifo_axil_wdata),
        .s_axi_wstrb   (fifo_axil_wstrb),
        .s_axi_wvalid  (fifo_axil_wvalid),
        .s_axi_wready  (fifo_axil_wready),
        .s_axi_bresp   (fifo_axil_bresp),
        .s_axi_bvalid  (fifo_axil_bvalid),
        .s_axi_bready  (fifo_axil_bready),
        .s_axi_araddr  (fifo_axil_araddr),
        .s_axi_arprot  (fifo_axil_arprot),
        .s_axi_arvalid (fifo_axil_arvalid),
        .s_axi_arready (fifo_axil_arready),
        .s_axi_rdata   (fifo_axil_rdata),
        .s_axi_rresp   (fifo_axil_rresp),
        .s_axi_rvalid  (fifo_axil_rvalid),
        .s_axi_rready  (fifo_axil_rready),

        // Inflow Stream
        .s_axis_tdata  (fifo_s_axis_tdata),
        .s_axis_tkeep  (fifo_s_axis_tkeep),
        .s_axis_tlast  (fifo_s_axis_tlast),
        .s_axis_tvalid (fifo_s_axis_tvalid),
        .s_axis_tready (fifo_s_axis_tready),

        // Outflow Stream to CRC Checker
        .m_axis_tdata  (fifo_m_axis_tdata),
        .m_axis_tkeep  (fifo_m_axis_tkeep),
        .m_axis_tlast  (fifo_m_axis_tlast),
        .m_axis_tvalid (fifo_m_axis_tvalid),
        .m_axis_tready (fifo_m_axis_tready),

        // Status & Interrupts
        .fifo_full_o   (fifo_full_o),
        .fifo_empty_o  (fifo_empty_o),
        .fifo_irq_o    (fifo_irq_sig),
        .fifo_error_o  (),
        .fifo_overflow_o(fifo_overflow_o)
    );

    // ------------------------------------------------------------------------
    // M06: Hardware CRC-32 Checker IP (crc_top via generic adapter)
    // ------------------------------------------------------------------------
    wire [31:0] crc_axil_awaddr;
    wire [2:0]  crc_axil_awprot;
    wire        crc_axil_awvalid;
    wire        crc_axil_awready;
    wire [31:0] crc_axil_wdata;
    wire [3:0]  crc_axil_wstrb;
    wire        crc_axil_wvalid;
    wire        crc_axil_wready;
    wire [1:0]  crc_axil_bresp;
    wire        crc_axil_bvalid;
    wire        crc_axil_bready;
    wire [31:0] crc_axil_araddr;
    wire [2:0]  crc_axil_arprot;
    wire        crc_axil_arvalid;
    wire        crc_axil_arready;
    wire [31:0] crc_axil_rdata;
    wire [1:0]  crc_axil_rresp;
    wire        crc_axil_rvalid;
    wire        crc_axil_rready;

    axi4_to_axi4lite_generic_adapter #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .ID_WIDTH  (ID_WIDTH)
    ) u_crc_adapter (
        .clk           (clk),
        .rst           (rst),

        .s_axi_awid    (m06_awid),
        .s_axi_awaddr  (m06_awaddr),
        .s_axi_awlen   (m06_awlen),
        .s_axi_awsize  (m06_awsize),
        .s_axi_awburst (m06_awburst),
        .s_axi_awlock  (m06_awlock),
        .s_axi_awcache (m06_awcache),
        .s_axi_awprot  (m06_awprot),
        .s_axi_awqos   (m06_awqos),
        .s_axi_awregion(m06_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m06_awvalid),
        .s_axi_awready (m06_awready),

        .s_axi_wdata   (m06_wdata),
        .s_axi_wstrb   (m06_wstrb),
        .s_axi_wlast   (m06_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m06_wvalid),
        .s_axi_wready  (m06_wready),

        .s_axi_bid     (m06_bid),
        .s_axi_bresp   (m06_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m06_bvalid),
        .s_axi_bready  (m06_bready),

        .s_axi_arid    (m06_arid),
        .s_axi_araddr  (m06_araddr),
        .s_axi_arlen   (m06_arlen),
        .s_axi_arsize  (m06_arsize),
        .s_axi_arburst (m06_arburst),
        .s_axi_arlock  (m06_arlock),
        .s_axi_arcache (m06_arcache),
        .s_axi_arprot  (m06_arprot),
        .s_axi_arqos   (m06_arqos),
        .s_axi_arregion(m06_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m06_arvalid),
        .s_axi_arready (m06_arready),

        .s_axi_rid     (m06_rid),
        .s_axi_rdata   (m06_rdata),
        .s_axi_rresp   (m06_rresp),
        .s_axi_rlast   (m06_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m06_rvalid),
        .s_axi_rready  (m06_rready),

        // AXI4-Lite downstream
        .m_axil_awaddr (crc_axil_awaddr),
        .m_axil_awprot (crc_axil_awprot),
        .m_axil_awvalid(crc_axil_awvalid),
        .m_axil_awready(crc_axil_awready),
        .m_axil_wdata  (crc_axil_wdata),
        .m_axil_wstrb  (crc_axil_wstrb),
        .m_axil_wvalid (crc_axil_wvalid),
        .m_axil_wready (crc_axil_wready),
        .m_axil_bresp  (crc_axil_bresp),
        .m_axil_bvalid (crc_axil_bvalid),
        .m_axil_bready (crc_axil_bready),
        .m_axil_araddr (crc_axil_araddr),
        .m_axil_arprot (crc_axil_arprot),
        .m_axil_arvalid(crc_axil_arvalid),
        .m_axil_arready(crc_axil_arready),
        .m_axil_rdata  (crc_axil_rdata),
        .m_axil_rresp  (crc_axil_rresp),
        .m_axil_rvalid (crc_axil_rvalid),
        .m_axil_rready (crc_axil_rready)
    );

    crc_top #(
        .AXI_DATA_WIDTH(32),
        .AXI_ADDR_WIDTH(32)
    ) u_crc_checker (
        .clk           (clk),
        .rst_n         (rst_n),

        .s_axi_awaddr  (crc_axil_awaddr),
        .s_axi_awprot  (crc_axil_awprot),
        .s_axi_awvalid (crc_axil_awvalid),
        .s_axi_awready (crc_axil_awready),
        .s_axi_wdata   (crc_axil_wdata),
        .s_axi_wstrb   (crc_axil_wstrb),
        .s_axi_wvalid  (crc_axil_wvalid),
        .s_axi_wready  (crc_axil_wready),
        .s_axi_bresp   (crc_axil_bresp),
        .s_axi_bvalid  (crc_axil_bvalid),
        .s_axi_bready  (crc_axil_bready),
        .s_axi_araddr  (crc_axil_araddr),
        .s_axi_arprot  (crc_axil_arprot),
        .s_axi_arvalid (crc_axil_arvalid),
        .s_axi_arready (crc_axil_arready),
        .s_axi_rdata   (crc_axil_rdata),
        .s_axi_rresp   (crc_axil_rresp),
        .s_axi_rvalid  (crc_axil_rvalid),
        .s_axi_rready  (crc_axil_rready),

        // Stream input from Packet FIFO
        .s_axis_tdata  (fifo_m_axis_tdata),
        .s_axis_tkeep  (fifo_m_axis_tkeep),
        .s_axis_tlast  (fifo_m_axis_tlast),
        .s_axis_tvalid (fifo_m_axis_tvalid),
        .s_axis_tready (fifo_m_axis_tready),

        // Status outputs
        .crc_pass_o    (crc_pass_o),
        .crc_error_o   (crc_error_o),
        .crc_done_o    (crc_done_o),
        .crc_busy_o    (crc_busy_o),
        .irq_o         (crc_irq_sig)
    );

    // ------------------------------------------------------------------------
    // M07: Packet Counter IP (packet_counter_axi)
    // ------------------------------------------------------------------------
    // Event pulse generation
    wire event_packet_received = fifo_s_axis_tvalid && fifo_s_axis_tready && fifo_s_axis_tlast;
    wire event_packet_processed = crc_done_o;
    wire event_crc_error       = crc_error_o;
    wire event_fifo_overflow   = fifo_overflow_o;

    assign packet_received_o   = event_packet_received;
    assign packet_processed_o  = event_packet_processed;

    packet_counter_axi #(
        .DATA_WIDTH    (DATA_WIDTH),
        .ADDR_WIDTH    (ADDR_WIDTH),
        .ID_WIDTH      (ID_WIDTH),
        .COUNTER_WIDTH (32)
    ) u_packet_counter (
        .clk           (clk),
        .rst           (rst),

        // Event pulse inputs
        .packet_received (event_packet_received),
        .packet_processed(event_packet_processed),
        .crc_error       (event_crc_error),
        .fifo_overflow   (event_fifo_overflow),

        .s_axi_awid    (m07_awid),
        .s_axi_awaddr  (m07_awaddr),
        .s_axi_awlen   (m07_awlen),
        .s_axi_awsize  (m07_awsize),
        .s_axi_awburst (m07_awburst),
        .s_axi_awlock  (m07_awlock),
        .s_axi_awcache (m07_awcache),
        .s_axi_awprot  (m07_awprot),
        .s_axi_awqos   (m07_awqos),
        .s_axi_awregion(m07_awregion),
        .s_axi_awuser  (1'b0),
        .s_axi_awvalid (m07_awvalid),
        .s_axi_awready (m07_awready),

        .s_axi_wdata   (m07_wdata),
        .s_axi_wstrb   (m07_wstrb),
        .s_axi_wlast   (m07_wlast),
        .s_axi_wuser   (1'b0),
        .s_axi_wvalid  (m07_wvalid),
        .s_axi_wready  (m07_wready),

        .s_axi_bid     (m07_bid),
        .s_axi_bresp   (m07_bresp),
        .s_axi_buser   (),
        .s_axi_bvalid  (m07_bvalid),
        .s_axi_bready  (m07_bready),

        .s_axi_arid    (m07_arid),
        .s_axi_araddr  (m07_araddr),
        .s_axi_arlen   (m07_arlen),
        .s_axi_arsize  (m07_arsize),
        .s_axi_arburst (m07_arburst),
        .s_axi_arlock  (m07_arlock),
        .s_axi_arcache (m07_arcache),
        .s_axi_arprot  (m07_arprot),
        .s_axi_arqos   (m07_arqos),
        .s_axi_arregion(m07_arregion),
        .s_axi_aruser  (1'b0),
        .s_axi_arvalid (m07_arvalid),
        .s_axi_arready (m07_arready),

        .s_axi_rid     (m07_rid),
        .s_axi_rdata   (m07_rdata),
        .s_axi_rresp   (m07_rresp),
        .s_axi_rlast   (m07_rlast),
        .s_axi_ruser   (),
        .s_axi_rvalid  (m07_rvalid),
        .s_axi_rready  (m07_rready),

        .irq_o         (counter_irq_sig)
    );

    // ------------------------------------------------------------------------
    // Packet Datapath Source Multiplexing
    // (Internal Generator vs External Pin Drive)
    // ------------------------------------------------------------------------
    wire [31:0] int_axis_tdata;
    wire [3:0]  int_axis_tkeep;
    wire        int_axis_tlast;
    wire        int_axis_tvalid;
    wire        int_axis_tready;

    generate
        if (USE_INTERNAL_PACKET_SOURCE == 1) begin: gen_internal_packet_source
            packet_source #(
                .DATA_WIDTH       (DATA_WIDTH),
                .DEFAULT_PKT_WORDS(4)
            ) u_packet_source (
                .clk          (clk),
                .rst_n        (rst_n),
                .enable       (1'b1),
                .trigger_pulse(1'b0),
                .pkt_words    (16'd4),
                .inter_pkt_gap(8'd2),
                .inject_error (1'b0),
                .m_axis_tdata (int_axis_tdata),
                .m_axis_tkeep (int_axis_tkeep),
                .m_axis_tlast (int_axis_tlast),
                .m_axis_tvalid(int_axis_tvalid),
                .m_axis_tready(int_axis_tready),
                .packet_sent_o(),
                .busy_o       ()
            );

            assign fifo_s_axis_tdata  = int_axis_tdata;
            assign fifo_s_axis_tkeep  = int_axis_tkeep;
            assign fifo_s_axis_tlast  = int_axis_tlast;
            assign fifo_s_axis_tvalid = int_axis_tvalid;
            assign int_axis_tready    = fifo_s_axis_tready;
            assign ext_axis_tready    = 1'b0;
        end else begin: gen_external_packet_source
            assign fifo_s_axis_tdata  = ext_axis_tdata;
            assign fifo_s_axis_tkeep  = ext_axis_tkeep;
            assign fifo_s_axis_tlast  = ext_axis_tlast;
            assign fifo_s_axis_tvalid = ext_axis_tvalid;
            assign ext_axis_tready    = fifo_s_axis_tready;
            assign int_axis_tready    = 1'b0;
        end
    endgenerate

endmodule
`resetall
