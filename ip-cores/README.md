# Standalone & Lab-Provided Hardware IP Cores

Additional RTL and hardware IP work carried out during Honours Lab 316 alongside the main [Packet Buffering & Data Integrity SoC](../packet-buffering-soc/).

> **Role & Attribution Note:**
> - **Main Project vs. Additional IPs:** All custom IPs inside the main project ([`packet-buffering-soc/`](../packet-buffering-soc/)) were designed and verified as part of this Honours project (using the open-source CHIPS Alliance VeeR EL2 processor core).
> - **Lab-Provided / Open-Source IPs Below:** Several of the cores in this folder (such as UART, I2C, AES, SPI, and AXI interconnect) were provided as lab/open-source IPs for study and bring-up. My work on those cores focused on **verification, testing, and integrating them together with a RISC-V processor as an SoC**. Original `LICENSE` files and `README.md` credits are preserved inside their respective directories.

| Directory | Description | Scope / Notes |
|:---|:---|:---|
| [`async-fifo-cdc-fault-detection/`](async-fifo-cdc-fault-detection/) | Self-diagnosing Asynchronous FIFO with runtime CDC fault detection (Gray-code violation, overflow, underflow, pointer stall) | Designed & verified in Verilog HDL; feeds into the SoC Packet FIFO |
| [`axi-lite-uart/`](axi-lite-uart/) | AXI4-Lite UART IP core with FIFO, parity, testbench, and simulation waveforms | Verified, tested & integrated into SoC; waveforms recovered from prior repo |
| [`i2c-master/`](i2c-master/) | I2C Master IP core (RTL, testbench, docs, software, FuseSoC `.core`) | Lab-provided IP — tested & verified |
| [`aes-core/`](aes-core/) | AES-128 cryptographic core IP with AXI slave wrapper, testbench & synthesis scripts | Verified & integrated with AXI/SoC testbench |
| [`axi-lite-spi/`](axi-lite-spi/) | AXI4-Lite SPI IP core (`m4j0rt0m` family, same as `axi-lite-uart`) | Lab-provided IP — tested & verified |
| [`spi-master/`](spi-master/) | SPI Master IP (Verilog & VHDL) | Lab-provided IP — tested & verified |
| [`uart-vhdl/`](uart-vhdl/) | Lightweight VHDL UART IP | Lab-provided IP — tested & verified |
| [`verilog-axi-interconnect/`](verilog-axi-interconnect/) | Verilog AXI interconnect RTL & testbench | Lab-provided IP — tested & used for SoC integration reference |

> **Excluded by request:** `blue-crc`, `AXI4-Lite-PWM-Controller-IP-Zynq-PYNQ`, and `ethmac` are intentionally omitted from this repository.
