`ifndef UART_AGENT_SV
`define UART_AGENT_SV

class uart_agent extends uvm_agent;
    virtual uart_if  vif;
    uart_config      cfg;
    uart_driver      drv;
    uart_monitor     mon;
    uart_sequencer   seqr;

    `uvm_component_utils(uart_agent)

    function new(string name = "uart_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (cfg == null) begin
            if (!uvm_config_db#(uart_config)::get(this, "", "cfg", cfg)) begin
                cfg = uart_config::type_id::create("cfg");
            end
        end

        if (vif == null && cfg != null && cfg.vif != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual uart_if)::get(this, "", "uart_vif", vif));
            end
        end
        if (cfg != null && cfg.vif == null) begin
            cfg.vif = vif;
        end

        mon = uart_monitor::type_id::create("mon", this);

        if (cfg.is_active == UVM_ACTIVE) begin
            drv  = uart_driver::type_id::create("drv", this);
            seqr = uart_sequencer::type_id::create("seqr", this);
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
