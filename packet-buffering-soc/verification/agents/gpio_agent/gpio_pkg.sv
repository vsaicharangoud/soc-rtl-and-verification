`ifndef GPIO_PKG_SV
`define GPIO_PKG_SV

package gpio_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "gpio_transaction.sv"
    `include "gpio_config.sv"
    `include "gpio_sequencer.sv"
    `include "gpio_driver.sv"
    `include "gpio_monitor.sv"
    `include "gpio_agent.sv"
    `include "sequences/gpio_base_sequence.sv"
    `include "sequences/gpio_stimulus_sequence.sv"
endpackage

`endif
