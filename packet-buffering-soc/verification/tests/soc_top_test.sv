`ifndef SOC_TOP_TEST_SV
`define SOC_TOP_TEST_SV

class soc_top_test extends soc_base_test;
    `uvm_component_utils(soc_top_test)

    function new(string name = "soc_top_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void configure_env();
        super.configure_env();
        cfg.uart_cfg.is_active = UVM_ACTIVE;
        cfg.gpio_cfg.is_active = UVM_ACTIVE;
        cfg.fifo_cfg.is_active = UVM_ACTIVE;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("SOC_TOP_TEST", "SoC Top Multi-VIP Test Active: UART, GPIO, and Packet FIFO VIPs running concurrently", UVM_LOW)
        $display("===============================================================================");
        $display(" [UVM TEST] SoC Top Multi-VIP Verification Running (UART + GPIO + Packet FIFO) ");
        $display("===============================================================================");
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
