`ifndef GPIO_CONFIG_SV
`define GPIO_CONFIG_SV

class gpio_config extends uvm_object;
    uvm_active_passive_enum is_active       = UVM_ACTIVE;
    virtual gpio_if         vif;
    bit [31:0]              initial_gpio_i  = 32'hA5A5_1234;
    bit                     has_coverage    = 1'b0;
    bit                     has_checks      = 1'b1;

    `uvm_object_utils_begin(gpio_config)
        `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
        `uvm_field_int(initial_gpio_i, UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(has_coverage,   UVM_ALL_ON)
        `uvm_field_int(has_checks,     UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "gpio_config");
        super.new(name);
    endfunction
endclass

`endif
