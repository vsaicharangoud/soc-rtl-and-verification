`ifndef GPIO_MONITOR_SV
`define GPIO_MONITOR_SV

class gpio_monitor extends uvm_monitor;
    virtual gpio_if vif;
    uvm_analysis_port #(gpio_item) ap;

    `uvm_component_utils(gpio_monitor)

    function new(string n, uvm_component p);
        super.new(n, p);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
            void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
        end
    endfunction

    task run_phase(uvm_phase phase);
        logic [31:0] last_gpio_o  = 32'h0;
        logic [31:0] last_gpio_oe = 32'h0;
        bit first_sample = 1'b1;

        if (vif == null) begin
            if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
            end
        end

        `uvm_info("GPIO_VIP_MON", "GPIO VIP Monitor watching GPIO bus pins...", UVM_LOW)
        $display("[GPIO VIP MONITOR] Started watching GPIO interface at time %0t", $realtime);

        forever begin
            @(posedge vif.clk);
            if (first_sample || (vif.gpio_o !== last_gpio_o) || (vif.gpio_oe !== last_gpio_oe)) begin
                first_sample = 1'b0;
                last_gpio_o  = vif.gpio_o;
                last_gpio_oe = vif.gpio_oe;

                begin
                    gpio_item item = gpio_item::type_id::create("item");
                    item.gpio_i  = vif.gpio_i;
                    item.gpio_o  = vif.gpio_o;
                    item.gpio_oe = vif.gpio_oe;

                    `uvm_info("GPIO_VIP_MON", $sformatf("GPIO Bus State: gpio_o=0x%08X gpio_oe=0x%08X gpio_i=0x%08X",
                              item.gpio_o, item.gpio_oe, item.gpio_i), UVM_NONE)
                    $display("[GPIO VIP MONITOR] >>> GPIO STATE CHANGED: gpio_o=0x%08X gpio_oe=0x%08X gpio_i=0x%08X at time %0t <<<",
                             item.gpio_o, item.gpio_oe, item.gpio_i, $realtime);

                    ap.write(item);
                end
            end
        end
    endtask
endclass

`endif
