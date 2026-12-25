`ifndef GPIO_BASE_SEQUENCE_SV
`define GPIO_BASE_SEQUENCE_SV

class gpio_base_sequence extends uvm_sequence #(gpio_transaction);
    `uvm_object_utils(gpio_base_sequence)

    function new(string name = "gpio_base_sequence");
        super.new(name);
    endfunction
endclass

`endif
