`ifndef PACKET_FIFO_MONITOR_SV
`define PACKET_FIFO_MONITOR_SV

class packet_fifo_monitor extends uvm_monitor;
    virtual packet_fifo_if vif;
    packet_fifo_config     cfg;
    uvm_analysis_port #(packet_fifo_transaction) ap;

    `uvm_component_utils(packet_fifo_monitor)

    function new(string name = "packet_fifo_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (cfg == null) begin
            void'(uvm_config_db#(packet_fifo_config)::get(this, "", "cfg", cfg));
        end
        if (vif == null && cfg != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
            end
        end
    endfunction

    task run_phase(uvm_phase phase);
        int pkt_word_count = 0;

        `uvm_info("PACKET_FIFO_VIP_MON", "Packet FIFO VIP Monitor watching external AXI-Stream interface...", UVM_LOW)
        $display("[PACKET FIFO VIP MONITOR] Started watching ext_axis interface at time %0t", $realtime);

        forever begin
            @(posedge vif.clk);
            if (vif.ext_axis_tvalid && vif.ext_axis_tready) begin
                packet_fifo_transaction trans = packet_fifo_transaction::type_id::create("trans");
                trans.ext_axis_tdata  = vif.ext_axis_tdata;
                trans.ext_axis_tkeep  = vif.ext_axis_tkeep;
                trans.ext_axis_tvalid = vif.ext_axis_tvalid;
                trans.ext_axis_tlast  = vif.ext_axis_tlast;
                trans.ext_axis_tready = vif.ext_axis_tready;

                pkt_word_count++;
                `uvm_info("PACKET_FIFO_VIP_MON", $sformatf("Stream Beat Accepted: data=0x%08X keep=0x%X last=%b",
                          trans.ext_axis_tdata, trans.ext_axis_tkeep, trans.ext_axis_tlast), UVM_NONE)
                $display("[PACKET FIFO VIP MONITOR] >>> STREAM BEAT ACCEPTED: data=0x%08X keep=0x%X last=%b at time %0t <<<",
                         trans.ext_axis_tdata, trans.ext_axis_tkeep, trans.ext_axis_tlast, $realtime);

                ap.write(trans);

                if (trans.ext_axis_tlast) begin
                    $display("[PACKET FIFO VIP MONITOR] >>> COMPLETE PACKET ACCEPTED BY SOC (Total Words: %0d) at time %0t <<<",
                             pkt_word_count, $realtime);
                    pkt_word_count = 0;
                end
            end
        end
    endtask
endclass

`endif
