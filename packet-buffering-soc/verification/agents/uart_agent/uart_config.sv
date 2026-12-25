`ifndef UART_CONFIG_SV
`define UART_CONFIG_SV

class uart_config extends uvm_object;
    uvm_active_passive_enum is_active    = UVM_ACTIVE;
    virtual uart_if         vif;
    real                    baud_rate    = 115200.0;
    bit                     has_coverage = 1'b0;
    bit                     has_checks   = 1'b1;

    `uvm_object_utils_begin(uart_config)
        `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
        `uvm_field_real(baud_rate, UVM_ALL_ON)
        `uvm_field_int(has_coverage, UVM_ALL_ON)
        `uvm_field_int(has_checks, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "uart_config");
        super.new(name);
    endfunction
endclass

`endif
