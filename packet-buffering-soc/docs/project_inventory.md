# Project Inventory — RISC-V VeeR EL2 SoC Packet Buffering

**Date:** 2026-10-31  
**Project root:** `soc_project_packet_buffering/`  
**Simulation tool:** Synopsys VCS U-2023.03 (`/home/student/snps_tools_target/vcs/U-2023.03`)  
**VCS license:** `27021@14.139.1.126`

---

## 1. Project Overview

This SoC implements **hardware packet buffering with data integrity checking** around a RISC-V VeeR EL2 core.

**Packet data flow:**

```
Testbench Packet Source (packet_source)
        |
        v  AXI-Stream
  [Packet FIFO]  <---> AXI4-Lite (CPU control/status)
        |
        v  AXI-Stream
  [CRC Checker]  <---> AXI4-Lite (CPU control/status)
        |
        v
     (result)
```

**Processor role:** The VeeR EL2 CPU reads packet counters and status registers from the FIFO and CRC IPs over AXI4-Lite, then reports results to the host via UART.

**Bus topology:** VeeR EL2 LSU (64-bit AXI4) → width-adapter wrapper → 32-bit AXI4 interconnect (3 masters × 8 slaves) → peripheral slaves.

---

## 2. IP Inventory

### 2.1 Complete and Verified IPs

| File Path | Module Name | Purpose | Bus Interface | Clock / Reset | Verification Status |
|---|---|---|---|---|---|
| `rtl/IPs/timer/timer_top.v` | `timer_top` | 32-bit Timer/Counter with compare match, one-shot/periodic, prescaler, PWM, and PIC IRQ | AXI4 subordinate (Slot M03 @ `0x0002_1000`) | `clk` / `rst` | **PASS** (9/9 VCS tests pass) |
| `rtl/IPs/gpio/gpio_top.v` | `gpio_top` | 32-bit General Purpose I/O with 2-FF CDC synchronizer, direction control, atomic set/clear, edge/level IRQ | AXI4 subordinate (Slot M04 @ `0x0002_2000`) | `clk` / `rst` | **PASS** (11/11 VCS tests pass) |
| `rtl/IPs/axi_ram/axi_ram.v` | `axi_ram` | 64KB synchronous RAM for Instruction (M00) & Data (M01) Memory | AXI4 subordinate (Slots M00 @ `0x0000_0000` & M01 @ `0x0001_0000`) | `clk` / `rst` | **PASS** (6/6 VCS tests pass) |
| `rtl/IPs/packet_source/packet_source.v` | `packet_source` | External Packet Stream generator feeding Packet FIFO | AXI-Stream master (`m_axis_*`) | `clk` / `rst_n` | **PASS** (8/8 VCS tests pass) |
| `rtl/IPs/packet_counter/packet_counter.v` | `packet_counter` / `packet_counter_axi` | Counts received, processed, CRC error, and overflow packets | AXI4 subordinate (Slot M07 @ `0x0002_5000`) | `clk` / `rst` | **PASS** (22/22 VCS tests pass) |
| `rtl/IPs/crc/crc_top.v` | `crc_top` | Top-level CRC-32 integrity verification IP | AXI4-Lite slave + AXI-Stream input | `clk` / `rst_n` | **PASS** (4/4 VCS tests pass) |
| `rtl/IPs/UART_IP/src/rtl/axi_uart_top.v` | `axi_uart_top` | AXI4-Lite UART peripheral | AXI4-Lite slave (via adapter) | `axi_aclk_i` / `fixed_clk_i` | Verified with LSU testbench |
| `rtl/wrappers/veer_lsu_axi64_to_axi32_wrapper.v` | `veer_lsu_axi64_to_axi32_wrapper` | Bridges VeeR EL2 LSU 64-bit AXI4 to 32-bit AXI4 interconnect | AXI4 master (32-bit out) / AXI4 slave (64-bit in) | `clk` / `rst_n` | Synthesizable, passes analysis |
| `rtl/interconnect/axi_interconnect_wrap_3x8.v` | `axi_interconnect_wrap_3x8` | 3-master × 8-slave AXI interconnect with address decode | AXI4, 32-bit data | `clk` / `rst` | Verified |
| `rtl/adapters/axi4_to_axi4lite_uart_adapter.v` | `axi4_to_axi4lite_uart_adapter` | Adapts 32-bit AXI4 bus to AXI4-Lite for UART IP | AXI4 slave → AXI4-Lite master | Internal | Verified |
| `rtl/RISC-V-VeeR-EL2/design/el2_veer_wrapper.sv` | `el2_veer_wrapper` | VeeR EL2 RISC-V processor wrapper | AXI4 LSU/IFU/SB (64-bit data, 32-bit addr) | `clk` / `rst_l` | Ready for SoC integration |

### 2.2 Available IPs (User Confirmed Correct)

| File Path | Module Name | Purpose | Bus Interface | Clock / Reset |
|---|---|---|---|---|
| `rtl/IPs/fifo/packet_fifo_top.v` | `packet_fifo_top` | Packet FIFO top-level; integrates AXI4-Lite slave + async FIFO | AXI4-Lite slave + AXI-Stream in/out | `aclk`/`aresetn`; `wr_clk`/`wr_rst_n` |

---

## 3. System Interconnect Address Map (Authoritative)

The 3-Master × 8-Slave Interconnect (`axi_interconnect_wrap_3x8.v`) routes all system transactions:

| Slot | Base Address | End Address | Size | Subordinate Peripheral | Status |
|---|---|---|---|---|---|
| **M00** | `0x0000_0000` | `0x0000_FFFF` | 64 KB | **Instruction Memory** (`axi_ram`) | **Created & Verified** |
| **M01** | `0x0001_0000` | `0x0001_FFFF` | 64 KB | **Data Memory** (`axi_ram`) | **Created & Verified** |
| **M02** | `0x0002_0000` | `0x0002_0FFF` | 4 KB | **UART Peripheral** (`axi_uart_top`) | **Present** |
| **M03** | `0x0002_1000` | `0x0002_1FFF` | 4 KB | **Timer IP** (`timer_top`) | **Created & Verified** |
| **M04** | `0x0002_2000` | `0x0002_2FFF` | 4 KB | **GPIO IP** (`gpio_top`) | **Created & Verified** |
| **M05** | `0x0002_3000` | `0x0002_3FFF` | 4 KB | **Packet FIFO** (`packet_fifo_top`) | **Present** |
| **M06** | `0x0002_4000` | `0x0002_4FFF` | 4 KB | **CRC-32 Checker** (`crc_top`) | **Present** |
| **M07** | `0x0002_5000` | `0x0002_5FFF` | 4 KB | **Packet Counter** (`packet_counter_axi`) | **Present & Verified** |

---

## 4. Master Connections

| Master Port | Source Module | Interface Width | Connection / Protocol |
|---|---|---|---|
| **S00** | VeeR EL2 IFU | 32-bit AXI4 | Instruction Fetch Unit |
| **S01** | VeeR EL2 LSU | 32-bit AXI4 (via 64-to-32 wrapper) | Load / Store Unit Data Bus |
| **S02** | VeeR EL2 SB | 32-bit AXI4 | System Bus / Debug Buffer |
