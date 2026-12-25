`ifndef GPIO_TRANSACTION_SV
`define GPIO_TRANSACTION_SV

class gpio_transaction extends uvm_sequence_item;
    rand bit [31:0] gpio_i;
    bit [31:0]      gpio_o;
    bit [31:0]      gpio_oe;

    `uvm_object_utils_begin(gpio_transaction)
        `uvm_field_int(gpio_i,  UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(gpio_o,  UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(gpio_oe, UVM_ALL_ON | UVM_HEX)
    `uvm_object_utils_end

    function new(string name = "gpio_transaction");
        super.new(name);
        gpio_i  = 32'h0;
        gpio_o  = 32'h0;
        gpio_oe = 32'h0;
    endfunction
endclass

// Typedef alias for compatibility
typedef gpio_transaction gpio_item;

`endif
