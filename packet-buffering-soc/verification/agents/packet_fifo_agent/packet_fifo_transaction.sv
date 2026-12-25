`ifndef PACKET_FIFO_TRANSACTION_SV
`define PACKET_FIFO_TRANSACTION_SV

class packet_fifo_transaction extends uvm_sequence_item;
    rand bit [31:0] ext_axis_tdata;
    rand bit [3:0]  ext_axis_tkeep;
    rand bit        ext_axis_tvalid;
    rand bit        ext_axis_tlast;
    bit             ext_axis_tready;

    `uvm_object_utils_begin(packet_fifo_transaction)
        `uvm_field_int(ext_axis_tdata,  UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(ext_axis_tkeep,  UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(ext_axis_tvalid, UVM_ALL_ON)
        `uvm_field_int(ext_axis_tlast,  UVM_ALL_ON)
        `uvm_field_int(ext_axis_tready, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "packet_fifo_transaction");
        super.new(name);
        ext_axis_tdata  = 32'h0;
        ext_axis_tkeep  = 4'hF;
        ext_axis_tvalid = 1'b0;
        ext_axis_tlast  = 1'b0;
        ext_axis_tready = 1'b0;
    endfunction
endclass

// Typedef alias for compatibility
typedef packet_fifo_transaction packet_fifo_item;

`endif
