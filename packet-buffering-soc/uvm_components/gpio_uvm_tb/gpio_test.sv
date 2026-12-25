`ifndef GPIO_TEST_SV
`define GPIO_TEST_SV

class gpio_test extends uvm_test;
    virtual gpio_if vif;
    gpio_env env;

    `uvm_component_utils(gpio_test)

    function new(string n, uvm_component p);
        super.new(n, p);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual gpio_if)::get(this, "", "vif", vif)) begin
            void'(uvm_config_db#(virtual gpio_if)::get(this, "", "gpio_vif", vif));
        end
        if (vif != null) begin
            uvm_config_db#(virtual gpio_if)::set(this, "env*", "vif", vif);
        end
        env = gpio_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("GPIO_TEST", "GPIO VIP Test active: driving stimulus on inputs & monitoring output pin states", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
