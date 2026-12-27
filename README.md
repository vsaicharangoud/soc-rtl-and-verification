# SoC RTL & Verification (`soc-rtl-and-verification`)

> **RISC-V VeeR EL2 • Packet Buffering & Data Integrity • AXI4 / AXI-Stream • UVM Verification • Reusable Hardware IP**

This repository consolidates the Honours Lab 316 work in **Digital VLSI, RTL Design, SoC Integration, and Functional Verification** carried out at the Department of Electronics and Communication Engineering, **Vasavi College of Engineering (Autonomous), Hyderabad** (2026–2027).

---

## Main Project — Packet Buffering & Data Integrity SoC

The primary focus of this repository is [`packet-buffering-soc/`](packet-buffering-soc/), a **RISC-V VeeR EL2 (RV32IMC) SoC** combining an autonomous hardware packet-buffering pipeline with memory-mapped control, status monitoring, and full UVM verification.

![RISC-V VeeR EL2 Based Hardware Packet Buffering and Data Integrity SoC](packet-buffering-soc/docs/diagrams/soc_architecture_block_diagram_final.jpg)

### Key Highlights
- **Processor:** Integrates the open-source **CHIPS Alliance VeeR EL2** (RV32IMC) core with custom 64-to-32 AXI4 IFU and LSU width adapters. *(Note: the VeeR EL2 core itself is an open-source third-party processor by Western Digital / CHIPS Alliance — it was reused and integrated into this SoC, not designed from scratch. See [`third_party/`](third_party/).)*
- **Author's Design Scope:** All custom datapath and peripheral IPs in the main project (`packet-buffering-soc/`) — including the Async Packet FIFO with CDC diagnostics, CRC-32 integrity engine, Packet Counter, Packet Source, GPIO, Timer/PWM, AXI RAM, AXI4-to-AXI4-Lite bridges, IFU/LSU wrappers, SoC integration, firmware, and UVM verification — were designed, implemented, and verified as part of this Honours project.
- **Interconnect:** 3-Master × 8-Slave AMBA **AXI4** 32-bit crossbar (`axi_interconnect_wrap_3x8`) with round-robin arbitration.
- **Autonomous Packet Datapath:** External AXI-Stream → **Dual-Clock Async Packet FIFO** (Gray-code CDC + fault diagnostics) → **CRC-32 Integrity Engine** → **Hardware Packet Statistics Counter**.
- **Peripherals:** 64 KB Instruction RAM, 64 KB Data RAM, UART 16550 (AXI4-Lite), 32-bit Timer/PWM, 32-bit Bidirectional GPIO, Packet FIFO CSRs, CRC-32 CSRs, and Packet Counter CSRs.
- **Verification:** Complete **IEEE 1800.2 UVM** multi-VIP environment (`gpio_agent`, `packet_fifo_agent`, `uart_agent`, virtual sequences, scoreboard) plus directed RTL/SoC testbenches and bare-metal C firmware.
- **EDA Flow:** Synopsys VCS U-2023.03 & Verdi U-2023.03-SP1.

See [`packet-buffering-soc/README.md`](packet-buffering-soc/README.md) for the memory map, verification structure, documentation index, and simulation instructions.

---

## Repository Structure

```text
.
├── README.md                              # Repository overview (this file)
├── .gitignore                             # VCS / Verdi / Vivado / firmware build ignores
│
├── packet-buffering-soc/                  # ★ MAIN PROJECT: Packet Buffering & Data Integrity SoC
│   ├── docs/                              # Final report, specs, address map, test plan, diagrams & waveforms
│   ├── rtl/                               # soc_top, cpu, interconnect, adapters, wrappers & SoC IPs
│   ├── verification/                      # Complete UVM multi-VIP verification environment (49 files)
│   ├── uvm_components/                    # VIP generators & standalone UVM testbenches
│   ├── tb/                                # Top-level & subsystem SV/Verilog testbenches
│   ├── sw/                                # Bare-metal C firmware, linker script, Makefile & program.hex
│   └── scripts/                           # Interconnect generator, VCS run script & run.f
│
├── ip-cores/                              # Additional Honours Lab & Reference Hardware IP Cores
│   ├── async-fifo-cdc-fault-detection/    # Self-diagnosing Async FIFO with runtime CDC fault detection
│   ├── axi-lite-uart/                     # AXI4-Lite UART IP core (with documentation & waveforms)
│   ├── i2c-master/                        # I2C Master IP core
│   ├── aes-core/                          # AES Core IP
│   ├── axi-lite-spi/                      # AXI4-Lite SPI IP core
│   ├── spi-master/                        # SPI Master IP (VHDL & Verilog)
│   ├── uart-vhdl/                         # Lightweight VHDL UART IP
│   └── verilog-axi-interconnect/          # Verilog AXI interconnect reference
│
├── archive/                               # Earlier design phase artifacts
│   └── reliable-data-transport/           # Phase-1 address maps, planning docs & earlier FIFO RTL
│
└── third_party/                           # External upstream dependencies (VeeR EL2 submodule guide)
```

---

## Additional Works & IP Index

For the additional Honours Lab IP cores provided under [`ip-cores/`](ip-cores/), the work focused on **testing, functional verification, and integrating them together with a RISC-V processor as an SoC** (while `async-fifo-cdc-fault-detection/` is a standalone CDC FIFO design). See [`ip-cores/README.md`](ip-cores/README.md) for details, scope, and attribution.

| Category | Module | Location |
|:---|:---|:---|
| **CDC / Buffering** | Self-Diagnosing Async FIFO with Runtime CDC Fault Detection | [`ip-cores/async-fifo-cdc-fault-detection/`](ip-cores/async-fifo-cdc-fault-detection/) |
| **Serial I/O** | AXI4-Lite UART IP Core (with waveform captures) | [`ip-cores/axi-lite-uart/`](ip-cores/axi-lite-uart/) |
| **Serial I/O** | I2C Master IP Core | [`ip-cores/i2c-master/`](ip-cores/i2c-master/) |
| **Serial I/O** | AXI4-Lite SPI IP Core | [`ip-cores/axi-lite-spi/`](ip-cores/axi-lite-spi/) |
| **Security** | AES Core IP | [`ip-cores/aes-core/`](ip-cores/aes-core/) |
| **Serial I/O** | SPI Master (VHDL/Verilog) & VHDL UART | [`ip-cores/spi-master/`](ip-cores/spi-master/), [`ip-cores/uart-vhdl/`](ip-cores/uart-vhdl/) |
| **Interconnect** | Verilog AXI Interconnect Reference | [`ip-cores/verilog-axi-interconnect/`](ip-cores/verilog-axi-interconnect/) |

---

## External Dependency Setup

To pull the **RISC-V VeeR EL2** processor core into `third_party/` (or link it into `packet-buffering-soc/rtl/`), follow [`third_party/README.md`](third_party/README.md).
