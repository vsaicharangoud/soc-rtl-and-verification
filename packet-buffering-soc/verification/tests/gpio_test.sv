`ifndef GPIO_TEST_SV
`define GPIO_TEST_SV

class gpio_test extends soc_base_test;
    `uvm_component_utils(gpio_test)

    function new(string name = "gpio_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void configure_env();
        super.configure_env();
        cfg.gpio_cfg.is_active = UVM_ACTIVE;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("GPIO_TEST", "GPIO Targeted Test Active: Driving stimulus and monitoring pin states", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
