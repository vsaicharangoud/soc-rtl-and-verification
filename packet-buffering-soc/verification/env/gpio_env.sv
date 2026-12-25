`ifndef GPIO_ENV_SV
`define GPIO_ENV_SV

class gpio_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(gpio_scoreboard)
    uvm_analysis_imp #(gpio_transaction, gpio_scoreboard) item_export;

    int total_gpio_events = 0;

    function new(string name = "gpio_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        item_export = new("item_export", this);
    endfunction

    virtual function void write(gpio_transaction item);
        total_gpio_events++;
        `uvm_info("GPIO_SCOREBOARD", $sformatf("Observed GPIO event #%0d: gpio_o=0x%08X gpio_oe=0x%08X gpio_i=0x%08X",
                  total_gpio_events, item.gpio_o, item.gpio_oe, item.gpio_i), UVM_HIGH)
    endfunction
endclass

class gpio_env extends uvm_env;
    gpio_agent      agent;
    gpio_scoreboard sb;

    `uvm_component_utils(gpio_env)

    function new(string name = "gpio_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = gpio_agent::type_id::create("agent", this);
        sb    = gpio_scoreboard::type_id::create("sb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.mon.ap.connect(sb.item_export);
    endfunction
endclass

`endif
