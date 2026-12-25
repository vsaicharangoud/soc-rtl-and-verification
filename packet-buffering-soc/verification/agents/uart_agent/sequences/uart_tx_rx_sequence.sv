`ifndef UART_TX_RX_SEQUENCE_SV
`define UART_TX_RX_SEQUENCE_SV

class uart_tx_rx_sequence extends uart_base_sequence;
    `uvm_object_utils(uart_tx_rx_sequence)

    rand bit [7:0] payload_bytes[];

    constraint c_payload_len {
        payload_bytes.size() inside {[1:16]};
    }

    function new(string name = "uart_tx_rx_sequence");
        super.new(name);
    endfunction

    task body();
        foreach (payload_bytes[i]) begin
            req = uart_transaction::type_id::create($sformatf("uart_req_%0d", i));
            start_item(req);
            req.data = payload_bytes[i];
            finish_item(req);
        end
    endtask
endclass

`endif
