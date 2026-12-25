`ifndef PACKET_FIFO_DRIVER_SV
`define PACKET_FIFO_DRIVER_SV

class packet_fifo_driver extends uvm_driver #(packet_fifo_transaction);
    virtual packet_fifo_if vif;
    packet_fifo_config     cfg;

    `uvm_component_utils(packet_fifo_driver)

    function new(string name = "packet_fifo_driver", uvm_component parent = null);
        super.new(name, parent);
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

    task drive_word(bit [31:0] data, bit [3:0] keep, bit is_last);
        vif.ext_axis_tvalid <= 1'b1;
        vif.ext_axis_tdata  <= data;
        vif.ext_axis_tkeep  <= keep;
        vif.ext_axis_tlast  <= is_last;
        do begin
            @(posedge vif.clk);
        end while (!vif.ext_axis_tready);
        vif.ext_axis_tvalid <= 1'b0;
        vif.ext_axis_tlast  <= 1'b0;
        vif.ext_axis_tdata  <= 32'h0;
    endtask

    task run_phase(uvm_phase phase);
        bit auto_inj = 1'b1;
        if (cfg != null) auto_inj = cfg.auto_inject_stimulus;

        if (vif != null) begin
            vif.ext_axis_tvalid <= 1'b0;
            vif.ext_axis_tdata  <= 32'h0;
            vif.ext_axis_tlast  <= 1'b0;
            vif.ext_axis_tkeep  <= 4'hF;

            // Wait for reset de-assertion
            #500us;
            @(posedge vif.clk);

            if (auto_inj) begin
                `uvm_info("PACKET_FIFO_VIP_DRV", "Starting Packet FIFO VIP Stimulus Injection into SoC...", UVM_LOW)
                $display("[PACKET FIFO VIP DRIVER] Injecting 4-word test packet into SoC at time %0t", $realtime);

                drive_word(32'hA1B2_C3D4, 4'hF, 1'b0);
                drive_word(32'h1122_3344, 4'hF, 1'b0);
                drive_word(32'h5566_7788, 4'hF, 1'b0);
                drive_word(32'h99AA_BBCC, 4'hF, 1'b1);

                $display("[PACKET FIFO VIP DRIVER] Successfully transmitted 4-word test packet to SoC at time %0t", $realtime);
            end

            // Also service sequencer items if available
            forever begin
                seq_item_port.try_next_item(req);
                if (req != null) begin
                    drive_word(req.ext_axis_tdata, req.ext_axis_tkeep, req.ext_axis_tlast);
                    seq_item_port.item_done();
                end else begin
                    @(posedge vif.clk);
                end
            end
        end
    endtask
endclass

`endif
