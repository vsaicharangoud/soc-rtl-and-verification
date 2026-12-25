`ifndef UART_PKG_SV
`define UART_PKG_SV

package uart_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "uart_transaction.sv"
    `include "uart_config.sv"
    `include "uart_sequencer.sv"
    `include "uart_driver.sv"
    `include "uart_monitor.sv"
    `include "uart_agent.sv"
    `include "sequences/uart_base_sequence.sv"
    `include "sequences/uart_tx_rx_sequence.sv"
endpackage

`endif
