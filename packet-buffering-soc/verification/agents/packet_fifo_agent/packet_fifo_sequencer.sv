`ifndef PACKET_FIFO_SEQUENCER_SV
`define PACKET_FIFO_SEQUENCER_SV

class packet_fifo_sequencer extends uvm_sequencer #(packet_fifo_transaction);
    `uvm_component_utils(packet_fifo_sequencer)

    function new(string name = "packet_fifo_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction
endclass

`endif
