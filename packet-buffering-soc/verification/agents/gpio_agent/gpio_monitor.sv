`ifndef GPIO_MONITOR_SV
`define GPIO_MONITOR_SV

class gpio_monitor extends uvm_monitor;
    virtual gpio_if vif;
    gpio_config     cfg;
    uvm_analysis_port #(gpio_transaction) ap;

    `uvm_component_utils(gpio_monitor)

    function new(string name = "gpio_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (cfg == null) begin
            void'(uvm_config_db#(gpio_config)::get(this, "", "cfg", cfg));
        end
        if (vif == null && cfg != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
            end
        end
    endfunction

    task run_phase(uvm_phase phase);
        logic [31:0] last_gpio_o  = 32'h0;
        logic [31:0] last_gpio_oe = 32'h0;
        bit first_sample = 1'b1;

        `uvm_info("GPIO_VIP_MON", "GPIO VIP Monitor watching GPIO bus pins...", UVM_LOW)
        $display("[GPIO VIP MONITOR] Started watching GPIO interface at time %0t", $realtime);

        forever begin
            @(posedge vif.clk);
            if (first_sample || (vif.gpio_o !== last_gpio_o) || (vif.gpio_oe !== last_gpio_oe)) begin
                first_sample = 1'b0;
                last_gpio_o  = vif.gpio_o;
                last_gpio_oe = vif.gpio_oe;

                begin
                    gpio_transaction trans = gpio_transaction::type_id::create("trans");
                    trans.gpio_i  = vif.gpio_i;
                    trans.gpio_o  = vif.gpio_o;
                    trans.gpio_oe = vif.gpio_oe;

                    `uvm_info("GPIO_VIP_MON", $sformatf("GPIO Bus State: gpio_o=0x%08X gpio_oe=0x%08X gpio_i=0x%08X",
                              trans.gpio_o, trans.gpio_oe, trans.gpio_i), UVM_NONE)
                    $display("[GPIO VIP MONITOR] >>> GPIO STATE CHANGED: gpio_o=0x%08X gpio_oe=0x%08X gpio_i=0x%08X at time %0t <<<",
                             trans.gpio_o, trans.gpio_oe, trans.gpio_i, $realtime);

                    ap.write(trans);
                end
            end
        end
    endtask
endclass

`endif
