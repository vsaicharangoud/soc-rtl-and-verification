`ifndef PACKET_FIFO_STREAM_SEQUENCE_SV
`define PACKET_FIFO_STREAM_SEQUENCE_SV

class packet_fifo_stream_sequence extends packet_fifo_base_sequence;
    `uvm_object_utils(packet_fifo_stream_sequence)

    rand bit [31:0] packet_words[];

    constraint c_pkt_len {
        packet_words.size() inside {[4:16]};
    }

    function new(string name = "packet_fifo_stream_sequence");
        super.new(name);
    endfunction

    task body();
        int total = packet_words.size();
        foreach (packet_words[i]) begin
            req = packet_fifo_transaction::type_id::create($sformatf("pkt_beat_%0d", i));
            start_item(req);
            req.ext_axis_tdata  = packet_words[i];
            req.ext_axis_tkeep  = 4'hF;
            req.ext_axis_tvalid = 1'b1;
            req.ext_axis_tlast  = (i == total - 1);
            finish_item(req);
        end
    endtask
endclass

`endif
