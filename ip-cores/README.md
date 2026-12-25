# Standalone & Reference Hardware IP Cores

Additional RTL and hardware IP work collected during Honours Lab 316 alongside the main [Packet Buffering & Data Integrity SoC](../packet-buffering-soc/).

| Directory | Description | Notes |
|:---|:---|:---|
| [`async-fifo-cdc-fault-detection/`](async-fifo-cdc-fault-detection/) | Self-diagnosing Asynchronous FIFO with runtime CDC fault detection (Gray-code violation, overflow, underflow, pointer stall) | Verilog HDL + report + waveforms; feeds into the SoC Packet FIFO |
| [`axi-lite-uart/`](axi-lite-uart/) | AXI4-Lite UART IP core with FIFO, parity, testbench, and simulation waveforms | Includes waveform captures recovered from previous repo |
| [`i2c-master/`](i2c-master/) | I2C Master IP core (RTL, testbench, docs, software, FuseSoC `.core`) | Clean copy without simulation artifacts |
| [`aes-core/`](aes-core/) | AES cryptographic core IP (RTL, bench, sim, synthesis scripts) | Single clean copy (duplicate `AES-IP/` removed) |
| [`axi-lite-spi/`](axi-lite-spi/) | AXI4-Lite SPI IP core | Same upstream family as `axi-lite-uart` (`m4j0rt0m`) |
| [`ethmac/`](ethmac/) | Ethernet MAC IP core | Extracted from lab IP archive |
| [`spi-master/`](spi-master/) | SPI Master IP (Verilog & VHDL) | Extracted from lab IP archive |
| [`uart-vhdl/`](uart-vhdl/) | Lightweight VHDL UART IP | Extracted from lab IP archive |
| [`verilog-axi-interconnect/`](verilog-axi-interconnect/) | Verilog AXI interconnect reference RTL | Extracted from lab IP archive |

> **Attribution:** Third-party open-source IP cores retain their original `LICENSE` files and `README.md` credits inside their respective directories.
>
> **Excluded by request:** `blue-crc` and `AXI4-Lite-PWM-Controller-IP-Zynq-PYNQ` are intentionally omitted from this repository.
