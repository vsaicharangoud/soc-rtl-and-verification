`ifndef SOC_TEST_PKG_SV
`define SOC_TEST_PKG_SV

package soc_test_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import uart_pkg::*;
    import gpio_pkg::*;
    import packet_fifo_pkg::*;
    import soc_env_pkg::*;

    `include "soc_base_test.sv"
    `include "uart_test.sv"
    `include "gpio_test.sv"
    `include "packet_fifo_test.sv"
    `include "soc_top_test.sv"
endpackage

`endif
