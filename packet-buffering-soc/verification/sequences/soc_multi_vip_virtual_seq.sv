`ifndef SOC_MULTI_VIP_VIRTUAL_SEQ_SV
`define SOC_MULTI_VIP_VIRTUAL_SEQ_SV

class soc_multi_vip_virtual_seq extends soc_base_virtual_seq;
    `uvm_object_utils(soc_multi_vip_virtual_seq)

    function new(string name = "soc_multi_vip_virtual_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info("SOC_VIRTUAL_SEQ", "Starting Coordinated Multi-VIP Stimulus across UART, GPIO, and FIFO...", UVM_LOW)

        // Stimulate GPIO if sequencer is present
        if (p_sequencer.gpio_seqr != null) begin
            gpio_stimulus_sequence gpio_seq = gpio_stimulus_sequence::type_id::create("gpio_seq");
            gpio_seq.input_patterns = new[2];
            gpio_seq.input_patterns[0] = 32'hA5A5_1234;
            gpio_seq.input_patterns[1] = 32'h5A5A_789A;
            gpio_seq.start(p_sequencer.gpio_seqr);
        end

        // Stream test packet into FIFO if sequencer is present
        if (p_sequencer.fifo_seqr != null) begin
            packet_fifo_stream_sequence fifo_seq = packet_fifo_stream_sequence::type_id::create("fifo_seq");
            fifo_seq.packet_words = new[4];
            fifo_seq.packet_words[0] = 32'hA1B2_C3D4;
            fifo_seq.packet_words[1] = 32'h1122_3344;
            fifo_seq.packet_words[2] = 32'h5566_7788;
            fifo_seq.packet_words[3] = 32'h99AA_BBCC;
            fifo_seq.start(p_sequencer.fifo_seqr);
        end
    endtask
endclass

`endif
