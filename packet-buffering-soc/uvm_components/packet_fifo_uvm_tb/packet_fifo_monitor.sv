`ifndef PACKET_FIFO_MONITOR_SV
`define PACKET_FIFO_MONITOR_SV

class packet_fifo_monitor extends uvm_monitor;
    virtual packet_fifo_if vif;
    uvm_analysis_port #(packet_fifo_item) ap;

    `uvm_component_utils(packet_fifo_monitor)

    function new(string n, uvm_component p);
        super.new(n, p);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
            void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
        end
    endfunction

    task run_phase(uvm_phase phase);
        int pkt_word_count = 0;

        if (vif == null) begin
            if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
            end
        end

        `uvm_info("PACKET_FIFO_VIP_MON", "Packet FIFO VIP Monitor watching external AXI-Stream interface...", UVM_LOW)
        $display("[PACKET FIFO VIP MONITOR] Started watching ext_axis interface at time %0t", $realtime);

        forever begin
            @(posedge vif.clk);
            if (vif.ext_axis_tvalid && vif.ext_axis_tready) begin
                packet_fifo_item item = packet_fifo_item::type_id::create("item");
                item.ext_axis_tdata  = vif.ext_axis_tdata;
                item.ext_axis_tkeep  = vif.ext_axis_tkeep;
                item.ext_axis_tvalid = vif.ext_axis_tvalid;
                item.ext_axis_tlast  = vif.ext_axis_tlast;
                item.ext_axis_tready = vif.ext_axis_tready;

                pkt_word_count++;
                `uvm_info("PACKET_FIFO_VIP_MON", $sformatf("Stream Beat Accepted: data=0x%08X keep=0x%X last=%b",
                          item.ext_axis_tdata, item.ext_axis_tkeep, item.ext_axis_tlast), UVM_NONE)
                $display("[PACKET FIFO VIP MONITOR] >>> STREAM BEAT ACCEPTED: data=0x%08X keep=0x%X last=%b at time %0t <<<",
                         item.ext_axis_tdata, item.ext_axis_tkeep, item.ext_axis_tlast, $realtime);

                ap.write(item);

                if (item.ext_axis_tlast) begin
                    $display("[PACKET FIFO VIP MONITOR] >>> COMPLETE PACKET ACCEPTED BY SOC (Total Words: %0d) at time %0t <<<",
                             pkt_word_count, $realtime);
                    pkt_word_count = 0;
                end
            end
        end
    endtask
endclass

`endif
