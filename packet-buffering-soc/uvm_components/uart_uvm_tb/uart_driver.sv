`ifndef UART_DRIVER_SV
`define UART_DRIVER_SV

class uart_driver extends uvm_driver #(uart_item);
    virtual uart_if vif;

    `uvm_component_utils(uart_driver)

    function new(string n, uvm_component p);
        super.new(n, p);
    endfunction

    task run_phase(uvm_phase phase);
        if (vif == null) begin
            if (!uvm_config_db#(virtual uart_if)::get(this, "", "vif", vif)) begin
                void'(uvm_config_db#(virtual uart_if)::get(this, "", "uart_vif", vif));
            end
        end
        if (vif != null) begin
            // Hold UART_RX idle (logic 1)
            vif.UART_RX <= 1'b1;
            forever begin
                seq_item_port.try_next_item(req);
                if (req != null) begin
                    @(posedge vif.clk);
                    seq_item_port.item_done();
                end else begin
                    @(posedge vif.clk);
                end
            end
        end
    endtask
endclass

`endif
