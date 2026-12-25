`ifndef PACKET_FIFO_AGENT_SV
`define PACKET_FIFO_AGENT_SV

class packet_fifo_agent extends uvm_agent;
    virtual packet_fifo_if  vif;
    packet_fifo_config      cfg;
    packet_fifo_driver      drv;
    packet_fifo_monitor     mon;
    packet_fifo_sequencer   seqr;

    `uvm_component_utils(packet_fifo_agent)

    function new(string name = "packet_fifo_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (cfg == null) begin
            if (!uvm_config_db#(packet_fifo_config)::get(this, "", "cfg", cfg)) begin
                cfg = packet_fifo_config::type_id::create("cfg");
            end
        end

        if (vif == null && cfg != null && cfg.vif != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
            end
        end
        if (cfg != null && cfg.vif == null) begin
            cfg.vif = vif;
        end

        mon = packet_fifo_monitor::type_id::create("mon", this);

        if (cfg.is_active == UVM_ACTIVE) begin
            drv  = packet_fifo_driver::type_id::create("drv", this);
            seqr = packet_fifo_sequencer::type_id::create("seqr", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        mon.vif = vif;
        mon.cfg = cfg;

        if (cfg.is_active == UVM_ACTIVE) begin
            drv.vif = vif;
            drv.cfg = cfg;
            drv.seq_item_port.connect(seqr.seq_item_export);
        end
    endfunction
endclass

`endif
