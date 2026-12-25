`ifndef GPIO_AGENT_SV
`define GPIO_AGENT_SV

class gpio_agent extends uvm_agent;
    virtual gpio_if vif;
    gpio_driver     drv;
    gpio_monitor    mon;
    gpio_sequencer  seqr;

    `uvm_component_utils(gpio_agent)

    function new(string n, uvm_component p);
        super.new(n, p);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
            void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
        end
        drv  = gpio_driver::type_id::create("drv", this);
        mon  = gpio_monitor::type_id::create("mon", this);
        seqr = gpio_sequencer::type_id::create("seqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(seqr.seq_item_export);
        if (vif != null) begin
            drv.vif = vif;
            mon.vif = vif;
        end
    endfunction
endclass

`endif
