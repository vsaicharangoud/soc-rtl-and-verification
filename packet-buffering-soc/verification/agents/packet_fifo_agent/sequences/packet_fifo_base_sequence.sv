`ifndef PACKET_FIFO_BASE_SEQUENCE_SV
`define PACKET_FIFO_BASE_SEQUENCE_SV

class packet_fifo_base_sequence extends uvm_sequence #(packet_fifo_transaction);
    `uvm_object_utils(packet_fifo_base_sequence)

    function new(string name = "packet_fifo_base_sequence");
        super.new(name);
    endfunction
endclass

`endif
