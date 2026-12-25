`ifndef SOC_ENV_SV
`define SOC_ENV_SV

class soc_env extends uvm_env;
    soc_env_config        cfg;
    uart_agent            u_uart_agent;
    gpio_agent            u_gpio_agent;
    packet_fifo_agent     u_packet_fifo_agent;
    soc_virtual_sequencer v_seqr;
    soc_scoreboard        sb;

    `uvm_component_utils(soc_env)

    function new(string name = "soc_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db#(soc_env_config)::get(this, "", "cfg", cfg)) begin
            cfg = soc_env_config::type_id::create("cfg");
        end

        // Pass sub-configs to agents
        uvm_config_db#(uart_config)::set(this, "u_uart_agent*", "cfg", cfg.uart_cfg);
        uvm_config_db#(gpio_config)::set(this, "u_gpio_agent*", "cfg", cfg.gpio_cfg);
        uvm_config_db#(packet_fifo_config)::set(this, "u_packet_fifo_agent*", "cfg", cfg.fifo_cfg);

        u_uart_agent        = uart_agent::type_id::create("u_uart_agent", this);
        u_gpio_agent        = gpio_agent::type_id::create("u_gpio_agent", this);
        u_packet_fifo_agent = packet_fifo_agent::type_id::create("u_packet_fifo_agent", this);

        if (cfg.has_virtual_sequencer) begin
            v_seqr = soc_virtual_sequencer::type_id::create("v_seqr", this);
        end

        if (cfg.has_scoreboard) begin
            sb = soc_scoreboard::type_id::create("sb", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (cfg.has_virtual_sequencer) begin
            if (u_uart_agent.seqr != null) v_seqr.uart_seqr = u_uart_agent.seqr;
            if (u_gpio_agent.seqr != null) v_seqr.gpio_seqr = u_gpio_agent.seqr;
            if (u_packet_fifo_agent.seqr != null) v_seqr.fifo_seqr = u_packet_fifo_agent.seqr;
        end

        if (cfg.has_scoreboard) begin
            u_uart_agent.mon.ap.connect(sb.uart_export);
            u_gpio_agent.mon.ap.connect(sb.gpio_export);
            u_packet_fifo_agent.mon.ap.connect(sb.fifo_export);
        end
    endfunction
endclass

`endif
