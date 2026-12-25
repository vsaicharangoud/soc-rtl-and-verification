`ifndef SOC_TOP_PKG_SV
`define SOC_TOP_PKG_SV

package soc_top_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import uart_pkg::*;
    import gpio_pkg::*;
    import packet_fifo_pkg::*;

    class soc_top_env extends uvm_env;
        uart_agent        u_uart_agent;
        gpio_agent        u_gpio_agent;
        packet_fifo_agent u_packet_fifo_agent;

        `uvm_component_utils(soc_top_env)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            u_uart_agent        = uart_agent::type_id::create("u_uart_agent", this);
            u_gpio_agent        = gpio_agent::type_id::create("u_gpio_agent", this);
            u_packet_fifo_agent = packet_fifo_agent::type_id::create("u_packet_fifo_agent", this);
        endfunction
    endclass

    class soc_top_test extends uvm_test;
        soc_top_env env;

        `uvm_component_utils(soc_top_test)

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = soc_top_env::type_id::create("env", this);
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

endpackage

`endif
