`ifndef PACKET_FIFO_TEST_SV
`define PACKET_FIFO_TEST_SV

class packet_fifo_test extends soc_base_test;
    `uvm_component_utils(packet_fifo_test)

    function new(string name = "packet_fifo_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void configure_env();
        super.configure_env();
        cfg.fifo_cfg.is_active = UVM_ACTIVE;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("PACKET_FIFO_TEST", "Packet FIFO Targeted Test Active: Streaming packets into SoC datapath", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
