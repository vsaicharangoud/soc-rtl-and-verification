`ifndef SOC_BASE_TEST_SV
`define SOC_BASE_TEST_SV

class soc_base_test extends uvm_test;
    soc_env        env;
    soc_env_config cfg;

    `uvm_component_utils(soc_base_test)

    function new(string name = "soc_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        cfg = soc_env_config::type_id::create("cfg");
        configure_env();
        uvm_config_db#(soc_env_config)::set(this, "env", "cfg", cfg);
        env = soc_env::type_id::create("env", this);
    endfunction

    virtual function void configure_env();
        // Default configuration: all VIPs active with scoreboard and virtual sequencer
        cfg.has_scoreboard        = 1'b1;
        cfg.has_virtual_sequencer = 1'b1;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_info("SOC_BASE_TEST", "SoC Base Test Active: Running simulation...", UVM_LOW)
        #200ms;
        phase.drop_objection(this);
    endtask
endclass

`endif
