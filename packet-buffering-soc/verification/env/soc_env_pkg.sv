`ifndef SOC_ENV_PKG_SV
`define SOC_ENV_PKG_SV

package soc_env_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    import uart_pkg::*;
    import gpio_pkg::*;
    import packet_fifo_pkg::*;

    `include "uart_env.sv"
    `include "gpio_env.sv"
    `include "packet_fifo_env.sv"
    `include "soc_env_config.sv"
    `include "soc_virtual_sequencer.sv"
    `include "soc_scoreboard.sv"
    `include "soc_env.sv"
endpackage

`endif
