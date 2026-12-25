`ifndef UART_TEST_SV
`define UART_TEST_SV

class uart_test extends soc_base_test;
    `uvm_component_utils(uart_test)

    function new(string name = "uart_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void configure_env();
        super.configure_env();
        cfg.uart_cfg.is_active = UVM_ACTIVE;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("UART_TEST", "UART Targeted Test Active: Monitoring & verifying UART communication", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
