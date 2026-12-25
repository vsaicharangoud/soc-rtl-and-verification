`ifndef PACKET_FIFO_CONFIG_SV
`define PACKET_FIFO_CONFIG_SV

class packet_fifo_config extends uvm_object;
    uvm_active_passive_enum is_active            = UVM_ACTIVE;
    virtual packet_fifo_if  vif;
    bit                     auto_inject_stimulus = 1'b1;
    bit                     has_coverage         = 1'b0;
    bit                     has_checks           = 1'b1;

    `uvm_object_utils_begin(packet_fifo_config)
        `uvm_field_enum(uvm_active_passive_enum, is_active, UVM_ALL_ON)
        `uvm_field_int(auto_inject_stimulus, UVM_ALL_ON)
        `uvm_field_int(has_coverage,         UVM_ALL_ON)
        `uvm_field_int(has_checks,           UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "packet_fifo_config");
        super.new(name);
    endfunction
endclass

`endif
