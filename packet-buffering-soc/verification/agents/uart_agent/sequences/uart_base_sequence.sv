`ifndef UART_BASE_SEQUENCE_SV
`define UART_BASE_SEQUENCE_SV

class uart_base_sequence extends uvm_sequence #(uart_transaction);
    `uvm_object_utils(uart_base_sequence)

    function new(string name = "uart_base_sequence");
        super.new(name);
    endfunction
endclass

`endif
