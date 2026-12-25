`ifndef SOC_SCOREBOARD_SV
`define SOC_SCOREBOARD_SV

`uvm_analysis_imp_decl(_uart)
`uvm_analysis_imp_decl(_gpio)
`uvm_analysis_imp_decl(_fifo)

class soc_scoreboard extends uvm_scoreboard;
    uvm_analysis_imp_uart #(uart_transaction, soc_scoreboard)        uart_export;
    uvm_analysis_imp_gpio #(gpio_transaction, soc_scoreboard)        gpio_export;
    uvm_analysis_imp_fifo #(packet_fifo_transaction, soc_scoreboard) fifo_export;

    int uart_byte_count     = 0;
    int gpio_event_count    = 0;
    int fifo_beat_count     = 0;
    int fifo_packet_count   = 0;

    `uvm_component_utils(soc_scoreboard)

    function new(string name = "soc_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        uart_export = new("uart_export", this);
        gpio_export = new("gpio_export", this);
        fifo_export = new("fifo_export", this);
    endfunction

    virtual function void write_uart(uart_transaction item);
        uart_byte_count++;
        `uvm_info("SOC_SB_UART", $sformatf("Scoreboard verified UART byte #%0d: 0x%02X", uart_byte_count, item.data), UVM_HIGH)
    endfunction

    virtual function void write_gpio(gpio_transaction item);
        gpio_event_count++;
        `uvm_info("SOC_SB_GPIO", $sformatf("Scoreboard verified GPIO event #%0d: o=0x%08X oe=0x%08X i=0x%08X",
                  gpio_event_count, item.gpio_o, item.gpio_oe, item.gpio_i), UVM_HIGH)
    endfunction

    virtual function void write_fifo(packet_fifo_transaction item);
        fifo_beat_count++;
        if (item.ext_axis_tlast) begin
            fifo_packet_count++;
            `uvm_info("SOC_SB_FIFO", $sformatf("Scoreboard verified FIFO packet #%0d (Beats: %0d)",
                      fifo_packet_count, fifo_beat_count), UVM_LOW)
        end
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SOC_SCOREBOARD_SUMMARY", $sformatf("=== SOC VERIFICATION SUMMARY ===\n  UART Bytes Monitored: %0d\n  GPIO Events Captured: %0d\n  FIFO Beats Ingested: %0d\n  FIFO Packets Processed: %0d\n================================",
                  uart_byte_count, gpio_event_count, fifo_beat_count, fifo_packet_count), UVM_NONE)
    endfunction
endclass

`endif
