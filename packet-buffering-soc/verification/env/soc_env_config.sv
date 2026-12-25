`ifndef SOC_ENV_CONFIG_SV
`define SOC_ENV_CONFIG_SV

class soc_env_config extends uvm_object;
    uart_config        uart_cfg;
    gpio_config        gpio_cfg;
    packet_fifo_config fifo_cfg;

    bit has_scoreboard        = 1'b1;
    bit has_virtual_sequencer = 1'b1;

    `uvm_object_utils_begin(soc_env_config)
        `uvm_field_object(uart_cfg, UVM_ALL_ON)
        `uvm_field_object(gpio_cfg, UVM_ALL_ON)
        `uvm_field_object(fifo_cfg, UVM_ALL_ON)
        `uvm_field_int(has_scoreboard,        UVM_ALL_ON)
        `uvm_field_int(has_virtual_sequencer, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "soc_env_config");
        super.new(name);
        uart_cfg = uart_config::type_id::create("uart_cfg");
        gpio_cfg = gpio_config::type_id::create("gpio_cfg");
        fifo_cfg = packet_fifo_config::type_id::create("fifo_cfg");
    endfunction
endclass

`endif
