# RISC-V VeeR EL2 Packet Buffering & Data Integrity SoC

**Author:** V Sai Charan Goud  
**Institution:** Department of ECE, Vasavi College of Engineering (Autonomous), Hyderabad  
**Track:** B.E. ECE — Honours in System on Chip Design (2026–2027)  
**EDA Tools:** Synopsys VCS U-2023.03, Synopsys Verdi U-2023.03-SP1

---

## Overview

This project implements a **RISC-V VeeR EL2 (RV32IMC) based SoC** for autonomous hardware packet buffering and CRC-32 data integrity verification. It separates the **high-throughput AXI-Stream packet datapath** from the **CPU AXI4 control/status path**, enabling the processor to configure peripherals, track packet/error telemetry, handle vectored interrupts, and report results over UART.

> **Contribution & Attribution Note:**
> - **Reused Open-Source Processor:** This SoC uses the open-source **RISC-V VeeR EL2 (RV32IMC)** processor core from **Western Digital / CHIPS Alliance** ([`chipsalliance/Cores-VeeR-EL2`](https://github.com/chipsalliance/Cores-VeeR-EL2)). The processor core itself was **not created as part of this project** — it was reused and integrated.
> - **Main Project IPs & Integration:** All custom hardware IPs, bridges, and verification components developed for this main project — Packet FIFO (`packet_fifo_top`), CRC-32 Integrity Engine (`crc_top`), Packet Counter (`packet_counter_axi`), Packet Source (`packet_source`), GPIO (`gpio_top`), Timer/PWM (`timer_top`), AXI RAM (`axi_ram`), AXI4-to-AXI4-Lite adapters, IFU/LSU 64-to-32 width wrappers, SoC integration (`soc_top`), bare-metal firmware, and UVM verification — were **designed, implemented, and verified** as part of this Honours work.

![SoC Architecture Block Diagram](docs/diagrams/soc_architecture_block_diagram.png)

---

## System Memory Map

| Slot | Subordinate Target | Base Address | End Address | Size | Interface |
|:---:|:---|:---:|:---:|:---:|:---|
| **M00** | Instruction RAM (`axi_ram`) | `0x0000_0000` | `0x0000_FFFF` | 64 KB | AXI4 32-bit |
| **M01** | Data RAM (`axi_ram`) | `0x0001_0000` | `0x0001_FFFF` | 64 KB | AXI4 32-bit |
| **M02** | UART 16550 Controller | `0x0002_0000` | `0x0002_0FFF` | 4 KB | AXI4 → AXI4-Lite UART Adapter |
| **M03** | 32-bit Timer / Counter / PWM | `0x0002_1000` | `0x0002_1FFF` | 4 KB | AXI4 32-bit |
| **M04** | 32-bit Bidirectional GPIO | `0x0002_2000` | `0x0002_2FFF` | 4 KB | AXI4 32-bit |
| **M05** | Async Packet FIFO CSRs | `0x0002_3000` | `0x0002_3FFF` | 4 KB | AXI4 → AXI4-Lite Generic Adapter |
| **M06** | CRC-32 Integrity Engine CSRs | `0x0002_4000` | `0x0002_4FFF` | 4 KB | AXI4 → AXI4-Lite Generic Adapter |
| **M07** | Packet Statistics Counter | `0x0002_5000` | `0x0002_5FFF` | 4 KB | AXI4 32-bit (`packet_counter_axi`) |

Unmapped addresses (`0x0002_6000`–`0xFFFF_FFFF`) return `SLVERR`/`DECERR`.

---

## Directory Layout

- [`docs/`](docs/) — Final Honours report, abstract, architecture description, signals specification, address map (`SoC_Final_Address_Map.xlsx`), audit notes, test plan (`TP-001`–`TP-036`), status summary, block diagrams (`diagrams/`), and Verdi waveform captures (`waveforms/`).
- [`rtl/`](rtl/) — Top-level `soc_top.v`, `packet_counter_axi.v`, CPU subsystem & width adapters (`cpu/`, `wrappers/`), AXI4 crossbar (`interconnect/`), AXI4-to-AXI4-Lite bridges (`adapters/`), and all integrated IP cores (`ips/`: `axi_ram`, `crc`, `fifo`, `gpio`, `packet_counter`, `packet_source`, `timer`, `uart`).
- [`verification/`](verification/) — IEEE 1800.2 UVM multi-VIP environment (`agents/`, `env/`, `sequences/`, `tests/`).
- [`uvm_components/`](uvm_components/) — UVM TB generator scripts and standalone VIP testbenches.
- [`tb/`](tb/) — Top-level & subsystem testbenches (`tb_soc_top.sv`, `tb_axi_interconnect_wrap_1x8.v`, `tb_lsu_axi_interconnect_uart.v`).
- [`sw/`](sw/) — Bare-metal RISC-V C firmware, startup assembly, linker script, `Makefile`, `bin2hex.py`, and pre-generated `program.hex` (compiled `.o`/`.elf`/`.bin` artifacts are excluded via `.gitignore`).
- [`scripts/`](scripts/) — Interconnect wrapper generator (`axi_interconnect_wrap.py`), VCS simulation script (`run_tb.sh`), and filelist (`run.f`).

---

## Documentation Quick Links

- [Final Honours Project Report (PDF)](docs/Final_Honours_Project_Report.pdf)
- [Abstract (PDF)](docs/RISC-V_Honours_Project_Abstract.pdf)
- [Architecture Overview (PDF)](docs/RISC-V_Honours_Project_Architecture.pdf)
- [Architecture Description (DOCX)](docs/RISC-V_Honours_Architecture_Description.docx)
- [Signals Specification (PDF)](docs/RISC-V_Honours_Signals_Specification.pdf)
- [SoC Current Status & Verification Report](docs/SOC_PROJECT_CURRENT_STATUS.md)
- [Test Plan Summary (`TP-001`–`TP-036`)](docs/testplan_summary.md)
- [IP Inventory](docs/project_inventory.md)
- [Address Map Audit](docs/SoC_Final_Address_Map_Audit.md)

---

## Notes on Running Simulations

1. Clone or attach the **CHIPS Alliance VeeR EL2** core per [`../third_party/README.md`](../third_party/README.md).
2. Rebuild bare-metal firmware in `sw/` using `make` if modifying C sources (`program.hex` is provided for direct simulation).
3. Update tool/path entries in `scripts/run.f` and `scripts/run_tb.sh` to match your local VCS/Verdi installation.
