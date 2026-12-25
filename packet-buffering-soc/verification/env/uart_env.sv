`ifndef UART_ENV_SV
`define UART_ENV_SV

class uart_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(uart_scoreboard)
    uvm_analysis_imp #(uart_transaction, uart_scoreboard) item_export;

    int total_bytes_received = 0;

    function new(string name = "uart_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        item_export = new("item_export", this);
    endfunction

    virtual function void write(uart_transaction item);
        total_bytes_received++;
        `uvm_info("UART_SCOREBOARD", $sformatf("Observed UART byte #%0d: 0x%02X ('%c')",
                  total_bytes_received, item.data, (item.data >= 32 && item.data < 127) ? item.data : 8'h2E), UVM_HIGH)
    endfunction
endclass

class uart_env extends uvm_env;
    uart_agent      agent;
    uart_scoreboard sb;

    `uvm_component_utils(uart_env)

    function new(string name = "uart_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = uart_agent::type_id::create("agent", this);
        sb    = uart_scoreboard::type_id::create("sb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.mon.ap.connect(sb.item_export);
    endfunction
endclass

`endif
