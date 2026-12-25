`ifndef UART_MONITOR_SV
`define UART_MONITOR_SV

class uart_monitor extends uvm_monitor;
    virtual uart_if vif;
    uart_config     cfg;
    uvm_analysis_port #(uart_transaction) ap;

    `uvm_component_utils(uart_monitor)

    function new(string name = "uart_monitor", uvm_component parent = null);
        super.new(name, parent);
        ap = new("ap", this);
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

    task run_phase(uvm_phase phase);
        realtime bit_period = 8680.55ns; // 115200 baud default
        bit [7:0] rx_byte;
        string rx_buffer = "";

        if (cfg != null && cfg.baud_rate > 0.0) begin
            bit_period = (1_000_000_000.0 / cfg.baud_rate) * 1ns;
        end

        `uvm_info("UART_VIP_MONITOR", "UART VIP Monitor started run_phase. Monitoring vif.UART_TX...", UVM_LOW)
        $display("[UART VIP MONITOR] Started watching UART TX interface at time %0t", $realtime);

        forever begin
            // Wait for start bit (falling edge on UART_TX)
            @(negedge vif.UART_TX);

            // Wait 1.5 bit periods to sample center of bit 0
            #(bit_period * 1.5);

            // Sample 8 data bits (LSB first)
            for (int i = 0; i < 8; i++) begin
                rx_byte[i] = vif.UART_TX;
                if (i < 7) #(bit_period);
            end

            // Wait through stop bit
            #(bit_period);

            `uvm_info("UART_VIP_MONITOR", $sformatf("Received Byte from UART TX: 0x%02X ('%c')",
                      rx_byte, (rx_byte >= 32 && rx_byte < 127) ? rx_byte : 8'h2E), UVM_NONE)
            $display("[UART VIP MONITOR] >>> DATA RECEIVED FROM UART TX: 0x%02X ('%c') at time %0t <<<",
                     rx_byte, (rx_byte >= 32 && rx_byte < 127) ? rx_byte : 8'h2E, $realtime);

            // Write transaction to analysis port
            begin
                uart_transaction trans = uart_transaction::type_id::create("trans");
                trans.data    = rx_byte;
                trans.UART_TX = vif.UART_TX;
                trans.UART_RX = vif.UART_RX;
                ap.write(trans);
            end

            // Accumulate and display full text strings
            if (rx_byte == 8'h0A || rx_byte == 8'h0D) begin
                if (rx_buffer.len() > 0) begin
                    $display("[UART VIP MONITOR] >>> COMPLETE STRING CAPTURED: \"%s\" <<<", rx_buffer);
                    rx_buffer = "";
                end
            end else begin
                rx_buffer = {rx_buffer, string'(rx_byte)};
            end
        end
    endtask
endclass

`endif
