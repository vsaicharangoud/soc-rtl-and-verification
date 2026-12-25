`ifndef UART_TRANSACTION_SV
`define UART_TRANSACTION_SV

class uart_transaction extends uvm_sequence_item;
    rand bit [7:0] data;
    bit            UART_TX;
    bit            UART_RX;

    `uvm_object_utils_begin(uart_transaction)
        `uvm_field_int(data,    UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(UART_TX, UVM_ALL_ON)
        `uvm_field_int(UART_RX, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "uart_transaction");
        super.new(name);
        data    = 8'h00;
        UART_TX = 1'b1;
        UART_RX = 1'b1;
    endfunction
endclass

// Typedef alias for compatibility
typedef uart_transaction uart_item;

`endif
