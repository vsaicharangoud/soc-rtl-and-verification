`ifndef GPIO_STIMULUS_SEQUENCE_SV
`define GPIO_STIMULUS_SEQUENCE_SV

class gpio_stimulus_sequence extends gpio_base_sequence;
    `uvm_object_utils(gpio_stimulus_sequence)

    rand bit [31:0] input_patterns[];

    constraint c_patterns_len {
        input_patterns.size() inside {[1:8]};
    }

    function new(string name = "gpio_stimulus_sequence");
        super.new(name);
    endfunction

    task body();
        foreach (input_patterns[i]) begin
            req = gpio_transaction::type_id::create($sformatf("gpio_req_%0d", i));
            start_item(req);
            req.gpio_i = input_patterns[i];
            finish_item(req);
        end
    endtask
endclass

`endif
