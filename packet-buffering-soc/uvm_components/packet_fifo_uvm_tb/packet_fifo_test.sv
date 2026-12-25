`ifndef PACKET_FIFO_TEST_SV
`define PACKET_FIFO_TEST_SV

class packet_fifo_test extends uvm_test;
    virtual packet_fifo_if vif;
    packet_fifo_env env;

    `uvm_component_utils(packet_fifo_test)

    function new(string n, uvm_component p);
        super.new(n, p);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
            void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
        end
        if (vif != null) begin
            uvm_config_db#(virtual packet_fifo_if)::set(this, "env*", "vif", vif);
        end
        env = packet_fifo_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("PACKET_FIFO_TEST", "Packet FIFO VIP Test active: driving & monitoring streaming packet traffic into SoC", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
