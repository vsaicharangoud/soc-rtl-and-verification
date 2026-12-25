`ifndef GPIO_AGENT_SV
`define GPIO_AGENT_SV

class gpio_agent extends uvm_agent;
    virtual gpio_if vif;
    gpio_config     cfg;
    gpio_driver     drv;
    gpio_monitor    mon;
    gpio_sequencer  seqr;

    `uvm_component_utils(gpio_agent)

    function new(string name = "gpio_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (cfg == null) begin
            if (!uvm_config_db#(gpio_config)::get(this, "", "cfg", cfg)) begin
                cfg = gpio_config::type_id::create("cfg");
            end
        end

        if (vif == null && cfg != null && cfg.vif != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
            end
        end
        if (cfg != null && cfg.vif == null) begin
            cfg.vif = vif;
        end

        mon = gpio_monitor::type_id::create("mon", this);

        if (cfg.is_active == UVM_ACTIVE) begin
            drv  = gpio_driver::type_id::create("drv", this);
            seqr = gpio_sequencer::type_id::create("seqr", this);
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
