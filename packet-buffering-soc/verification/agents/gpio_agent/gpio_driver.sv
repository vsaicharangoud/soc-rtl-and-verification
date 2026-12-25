`ifndef GPIO_DRIVER_SV
`define GPIO_DRIVER_SV

class gpio_driver extends uvm_driver #(gpio_transaction);
    virtual gpio_if vif;
    gpio_config     cfg;

    `uvm_component_utils(gpio_driver)

    function new(string name = "gpio_driver", uvm_component parent = null);
        super.new(name, parent);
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
        bit [31:0] init_val = 32'hA5A5_1234;
        if (cfg != null) init_val = cfg.initial_gpio_i;

        if (vif != null) begin
            // Drive default initial pattern on GPIO inputs
            vif.gpio_i <= init_val;
            $display("[GPIO VIP DRIVER] Driving initial pattern 0x%08X on gpio_i at time %0t", init_val, $realtime);

            fork
                begin
                    // Dynamic stimulus update after reset deassertion (~600 us)
                    #600us;
                    @(posedge vif.clk);
                    vif.gpio_i <= 32'h5A5A_789A;
                    $display("[GPIO VIP DRIVER] Driving updated stimulus pattern 0x%08X on gpio_i at time %0t", 32'h5A5A_789A, $realtime);
                end
                begin
                    forever begin
                        seq_item_port.try_next_item(req);
                        if (req != null) begin
                            @(posedge vif.clk);
                            vif.gpio_i <= req.gpio_i;
                            $display("[GPIO VIP DRIVER] Sequence item driven on gpio_i = 0x%08X at time %0t", req.gpio_i, $realtime);
                            seq_item_port.item_done();
                        end else begin
                            @(posedge vif.clk);
                        end
                    end
                end
            join_none
        end
    endtask
endclass

`endif
