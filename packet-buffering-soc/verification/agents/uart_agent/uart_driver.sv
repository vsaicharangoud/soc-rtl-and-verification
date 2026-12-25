`ifndef UART_DRIVER_SV
`define UART_DRIVER_SV

class uart_driver extends uvm_driver #(uart_transaction);
    virtual uart_if vif;
    uart_config     cfg;

    `uvm_component_utils(uart_driver)

    function new(string name = "uart_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (cfg == null) begin
            void'(uvm_config_db#(uart_config)::get(this, "", "cfg", cfg));
        end
        if (vif == null && cfg != null) begin
            vif = cfg.vif;
        end
        if (vif == null) begin
            if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual uart_if)::get(this, "", "uart_vif", vif));
            end
        end
    endfunction

    task send_byte(bit [7:0] data);
        realtime bit_period = 8680.55ns; // 115200 baud
        if (cfg != null && cfg.baud_rate > 0.0) begin
            bit_period = (1_000_000_000.0 / cfg.baud_rate) * 1ns;
        end

        // Start bit
        vif.UART_RX <= 1'b0;
        #(bit_period);

        // 8 data bits (LSB first)
        for (int i = 0; i < 8; i++) begin
            vif.UART_RX <= data[i];
            #(bit_period);
        end

        // Stop bit
        vif.UART_RX <= 1'b1;
        #(bit_period);
    endtask

    task run_phase(uvm_phase phase);
        if (vif != null) begin
            vif.UART_RX <= 1'b1; // Idle high
            forever begin
                seq_item_port.try_next_item(req);
                if (req != null) begin
                    send_byte(req.data);
                    seq_item_port.item_done();
                end else begin
                    @(posedge vif.clk);
                end
            end
        end
    endtask
endclass

`endif
