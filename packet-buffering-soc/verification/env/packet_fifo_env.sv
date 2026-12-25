`ifndef PACKET_FIFO_ENV_SV
`define PACKET_FIFO_ENV_SV

class packet_fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(packet_fifo_scoreboard)
    uvm_analysis_imp #(packet_fifo_transaction, packet_fifo_scoreboard) item_export;

    int total_words_ingested = 0;
    int total_packets_ingested = 0;

    function new(string name = "packet_fifo_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        item_export = new("item_export", this);
    endfunction

    virtual function void write(packet_fifo_transaction item);
        total_words_ingested++;
        if (item.ext_axis_tlast) begin
            total_packets_ingested++;
            `uvm_info("FIFO_SCOREBOARD", $sformatf("Observed full packet #%0d (Total words: %0d)",
                      total_packets_ingested, total_words_ingested), UVM_LOW)
        end
    endfunction
endclass

class packet_fifo_env extends uvm_env;
    packet_fifo_agent      agent;
    packet_fifo_scoreboard sb;

    `uvm_component_utils(packet_fifo_env)

    function new(string name = "packet_fifo_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent = packet_fifo_agent::type_id::create("agent", this);
        sb    = packet_fifo_scoreboard::type_id::create("sb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.mon.ap.connect(sb.item_export);
    endfunction
endclass

`endif
