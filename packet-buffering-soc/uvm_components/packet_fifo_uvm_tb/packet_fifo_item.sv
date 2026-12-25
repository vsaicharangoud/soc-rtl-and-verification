`ifndef PACKET_FIFO_ITEM_SV
`define PACKET_FIFO_ITEM_SV

class packet_fifo_item extends uvm_sequence_item;
    rand bit [31:0] ext_axis_tdata;
    rand bit [3:0]  ext_axis_tkeep;
    rand bit        ext_axis_tvalid;
    rand bit        ext_axis_tlast;
    bit             ext_axis_tready;

    `uvm_object_utils_begin(packet_fifo_item)
        `uvm_field_int(ext_axis_tdata,  UVM_ALL_ON)
        `uvm_field_int(ext_axis_tkeep,  UVM_ALL_ON)
        `uvm_field_int(ext_axis_tvalid, UVM_ALL_ON)
        `uvm_field_int(ext_axis_tlast,  UVM_ALL_ON)
        `uvm_field_int(ext_axis_tready, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "packet_fifo_item");
        super.new(name);
        ext_axis_tkeep = 4'hF;
    endfunction
endclass

`endif
