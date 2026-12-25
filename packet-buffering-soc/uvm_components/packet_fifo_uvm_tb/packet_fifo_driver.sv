`ifndef PACKET_FIFO_DRIVER_SV
`define PACKET_FIFO_DRIVER_SV

class packet_fifo_driver extends uvm_driver #(packet_fifo_item);
    virtual packet_fifo_if vif;

    `uvm_component_utils(packet_fifo_driver)

    function new(string n, uvm_component p);
        super.new(n, p);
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
        if (vif == null) begin
            if (!uvm_config_db#(virtual packet_fifo_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual packet_fifo_if)::get(this, "", "packet_fifo_vif", vif));
            end
        end

        if (vif != null) begin
            vif.ext_axis_tvalid <= 1'b0;
            vif.ext_axis_tdata  <= 32'h0;
            vif.ext_axis_tlast  <= 1'b0;
            vif.ext_axis_tkeep  <= 4'hF;

            // Wait for reset de-assertion (simulate ~500 us)
            #500us;
            @(posedge vif.clk);

            `uvm_info("PACKET_FIFO_VIP_DRV", "Starting Packet FIFO VIP Stimulus Injection into SoC...", UVM_LOW)
            $display("[PACKET FIFO VIP DRIVER] Injecting 4-word test packet into SoC at time %0t", $realtime);

            // Drive 4-word packet into SoC
            drive_word(32'hA1B2_C3D4, 4'hF, 1'b0);
            drive_word(32'h1122_3344, 4'hF, 1'b0);
            drive_word(32'h5566_7788, 4'hF, 1'b0);
            drive_word(32'h99AA_BBCC, 4'hF, 1'b1);

            $display("[PACKET FIFO VIP DRIVER] Successfully transmitted 4-word test packet to SoC at time %0t", $realtime);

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
