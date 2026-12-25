`ifndef SOC_BASE_VIRTUAL_SEQ_SV
`define SOC_BASE_VIRTUAL_SEQ_SV

class soc_base_virtual_seq extends uvm_sequence;
    `uvm_object_utils(soc_base_virtual_seq)
    `uvm_declare_p_sequencer(soc_virtual_sequencer)

    function new(string name = "soc_base_virtual_seq");
        super.new(name);
    endfunction
endclass

`endif
