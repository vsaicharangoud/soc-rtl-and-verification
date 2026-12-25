# Comprehensive Verification & Test Plan: RISC-V VeeR EL2 Packet Buffering & Integrity SoC

**Document Version:** 1.0  
**Target SoC Top Module:** [`soc_top.v`](file:///home/student/Documents/HONOURS_316/316/soc_project_packet_buffering/rtl/soc_top.v)  
**Target Processor Core:** RISC-V VeeR EL2 Core Complex (`RV32IMC`) via [`veer_cpu_subsystem.sv`](file:///home/student/Documents/HONOURS_316/316/soc_project_packet_buffering/rtl/cpu/veer_cpu_subsystem.sv)  
**Primary Simulator:** Synopsys Chronologic VCS U-2023.03_Full64  

---

## 1. Executive Summary & SoC Architecture

The **Hardware Packet Buffering and Data Integrity Verification SoC** integrates an open-source, dual-issue 32-bit RISC-V VeeR EL2 processor core with an autonomous high-throughput packet processing pipeline and standard microcontroller peripherals through a high-performance 3x8 AXI4 crossbar interconnect.

```mermaid
flowchart TD
    subgraph CPU_SUBSYSTEM["RISC-V VeeR EL2 Core Complex"]
        VeeR["VeeR EL2 Core (RV32IMC)"]
        IFU_ADAPT["IFU 64-to-32 AXI4 Adapter"]
        LSU_ADAPT["LSU 64-to-32 AXI4 Adapter"]
        PIC["Programmable Interrupt Controller (PIC)"]
        VeeR -->|64-bit IFU| IFU_ADAPT
        VeeR -->|64-bit LSU| LSU_ADAPT
        PIC -->|Vectored IRQ| VeeR
    end

    subgraph INTERCONNECT["3x8 AXI4 32-Bit Crossbar Interconnect"]
        XBAR["axi_interconnect_wrap_3x8"]
    end

    IFU_ADAPT -->|S00: Instruction Fetch| XBAR
    LSU_ADAPT -->|S01: Data Load/Store| XBAR

    subgraph SUBORDINATES["AXI4 Subordinate Peripherals"]
        M00["M00: Instruction RAM (64KB)<br/>0x0000_0000 - 0x0000_FFFF"]
        M01["M01: Data RAM (64KB)<br/>0x0001_0000 - 0x0001_FFFF"]
        M02["M02: UART 16550 + Adapter<br/>0x0002_0000 - 0x0002_0FFF"]
        M03["M03: 32-bit Timer / PWM<br/>0x0002_1000 - 0x0002_1FFF"]
        M04["M04: 32-bit GPIO<br/>0x0002_2000 - 0x0002_2FFF"]
        M05["M05: Packet FIFO Registers<br/>0x0002_3000 - 0x0002_3FFF"]
        M06["M06: CRC-32 Checker Engine<br/>0x0002_4000 - 0x0002_4FFF"]
        M07["M07: Packet Statistics Counter<br/>0x0002_5000 - 0x0002_5FFF"]
    end

    XBAR --> M00
    XBAR --> M01
    XBAR --> M02
    XBAR --> M03
    XBAR --> M04
    XBAR --> M05
    XBAR --> M06
    XBAR --> M07

    subgraph STREAMING_DATAPATH["High-Throughput Packet Datapath"]
        PKT_SRC["Packet Source Generator (AXI-Stream)"]
        PKT_FIFO["Async Packet FIFO (Dual Clock)"]
        CRC_ENG["CRC-32 Hardware Engine"]
        PKT_SRC -->|AXI-Stream TX| PKT_FIFO
        PKT_FIFO -->|AXI-Stream RX| CRC_ENG
    end

    PKT_FIFO -.->|fifo_overflow pulse| M07
    CRC_ENG -.->|crc_err pulse| M07
    CRC_ENG -.->|packet_processed pulse| M07
    PKT_SRC -.->|packet_sent pulse| M07

    M03 -.->|IRQ 1: Timer Match| PIC
    M04 -.->|IRQ 2: GPIO Change| PIC
    M05 -.->|IRQ 3: FIFO Watermark| PIC
    M06 -.->|IRQ 4: CRC Error/Done| PIC
    M02 -.->|IRQ 5: UART Rx/Tx| PIC
    M07 -.->|IRQ 6: Overflow Error| PIC
```

---

## 2. Memory & Interrupt Mapping

### 2.1 Authoritative Memory Map

| Slot | Peripheral Description | Base Address | End Address | Size | AXI Protocol |
|:---:|:---|:---:|:---:|:---:|:---:|
| **M00** | Instruction RAM (Firmware Boot Code) | `0x0000_0000` | `0x0000_FFFF` | 64 KB | AXI4 Full 32-bit |
| **M01** | Data RAM (Stack, Heap, BSS) | `0x0001_0000` | `0x0001_FFFF` | 64 KB | AXI4 Full 32-bit |
| **M02** | UART 16550 Serial Controller | `0x0002_0000` | `0x0002_0FFF` | 4 KB | AXI4 $\rightarrow$ AXI4-Lite (Adapter) |
| **M03** | 32-bit Counter/Timer with Match & PWM | `0x0002_1000` | `0x0002_1FFF` | 4 KB | AXI4 Full 32-bit |
| **M04** | 32-bit General Purpose I/O (GPIO) | `0x0002_2000` | `0x0002_2FFF` | 4 KB | AXI4 Full 32-bit |
| **M05** | Packet FIFO Control & Status Registers | `0x0002_3000` | `0x0002_3FFF` | 4 KB | AXI4 $\rightarrow$ AXI4-Lite (Generic Adapter) |
| **M06** | CRC-32 Data Integrity Checker Registers | `0x0002_4000` | `0x0002_4FFF` | 4 KB | AXI4 $\rightarrow$ AXI4-Lite (Generic Adapter) |
| **M07** | Hardware Packet Statistics Counter | `0x0002_5000` | `0x0002_5FFF` | 4 KB | AXI4 Full 32-bit |

### 2.2 External Interrupt Mapping (VeeR EL2 PIC)

The VeeR EL2 Programmable Interrupt Controller (PIC) is configured with `pt.PIC_TOTAL_INT = 31`. Interrupt lines are assigned as:

| PIC Source ID | Peripheral Source | Trigger Type | Condition / Description |
|:---:|:---|:---:|:---|
| **IRQ 1** | Timer Core (`timer_top`) | Level/Edge (Configurable) | Timer match reached / PWM threshold match |
| **IRQ 2** | GPIO Controller (`gpio_top`) | Level/Edge (Configurable) | Pin change detection on configured input pins |
| **IRQ 3** | Packet FIFO (`packet_fifo_top`) | Level | Watermark threshold reached, FIFO full, or overflow |
| **IRQ 4** | CRC-32 Checker (`crc_top`) | Level | Packet verification complete or CRC mismatch detected |
| **IRQ 5** | UART IP (`axi_uart_top`) | Level | Rx FIFO character ready or Tx FIFO empty |
| **IRQ 6** | Packet Counter (`packet_counter_axi`) | Level | Event counter threshold or error counter increment |
| **IRQ 7..31**| Reserved / Unused | - | Tied to `1'b0` |

---

## 3. Verification Strategy & Multi-Tier Methodology

To ensure exhaustive functional coverage, testing is structured into four progressive tiers:

```
+--------------------------------------------------------------------------+
|                     Tier 4: End-to-End Bare-Metal Firmware               |
|      (VeeR EL2 Core boots, executes RV32IMC C code, reports via UART)    |
+--------------------------------------------------------------------------+
                                    ^
+--------------------------------------------------------------------------+
|                  Tier 3: Error Injection, CDC & Corner-Cases             |
|   (Corrupted CRCs, backpressure, FIFO overflow, bus error decoding traps)|
+--------------------------------------------------------------------------+
                                    ^
+--------------------------------------------------------------------------+
|                 Tier 2: Dedicated Packet Datapath Verification           |
| (AXI-Stream Source -> Async FIFO -> CRC-32 Checker -> Hardware Counter)  |
+--------------------------------------------------------------------------+
                                    ^
+--------------------------------------------------------------------------+
|             Tier 1: Bus & Subordinate Register Sanity Verification       |
|    (Single-beat & burst AXI4 read/write to memories and all 8 IPs)       |
+--------------------------------------------------------------------------+
```

### 3.1 Tier 1: Bus & Subordinate Register Sanity
- **Objective:** Validate that the 3x8 AXI4 crossbar properly routes requests from S00 (IFU) and S01 (LSU) to all 8 subordinate slots without address aliasing.
- **Method:** Bus Functional Models (BFMs) issue single-beat and burst transfers with unique ID tags across all boundary addresses. Check read/write data against golden register specifications.

### 3.2 Tier 2: Dedicated Packet Datapath Pipeline
- **Objective:** Validate real-time packet transport across clock boundaries without dropping or duplicating beats.
- **Method:** Packet Source injects parameterized Ethernet-style packets (variable lengths 4 to 256 words) into the Dual-Clock Packet FIFO. FIFO drains into CRC-32 checker. Compare calculated CRC with golden software polynomial calculation ($0x04C11DB7$).

### 3.3 Tier 3: Fault Injection, Stress & Corner Cases
- **Objective:** Verify system robustness under error conditions and boundary contention.
- **Scenarios:**
  - Inverted payload bits: Confirm CRC failure flag asserts and `crc_error` counter increments.
  - Sustained packet generation exceeding drain rate: Confirm FIFO full asserting backpressure (`tready = 0`), and intentional overflow generating pulse to `packet_counter_axi`.
  - Concurrent CPU memory access during continuous packet streaming: Verify crossbar arbiter prevents bus starvation.
  - Access to unmapped address holes (e.g., `0x0003_0000`): Verify interconnect returns `DECERR`/`SLVERR`.

### 3.4 Tier 4: VeeR EL2 Bare-Metal Firmware Application
- **Objective:** Validate complete autonomous system operation under true processor execution.
- **Flow:**
  1. Boot from Instruction RAM (`0x0000_0000`).
  2. Configure UART baud divisor and frame format.
  3. Program Timer for periodic system heartbeat.
  4. Enable Packet FIFO and CRC Checker interrupts in the PIC.
  5. Process packet buffers, verify CRC results, read Hardware Counter statistics.
  6. Print formatted test results, error logs, and `[PASS] ALL TESTS COMPLETED` message to the UART serial console.

---

## 4. Test Case Specification Matrix (TP-001 to TP-036)

| Test ID | Category | Module Under Test | Test Description | Test Scenario & Stimulus | Expected Results | Pass/Fail Criteria |
|:---:|:---:|:---:|:---|:---|:---|:---|
| **TP-001** | Reset | System / Top | Reset and Initialization Sequence | Apply active-low reset (`rst_n=0`) for 20 clock cycles, then release. Inspect CPU state, bus signals, and IP internal registers. | All control outputs deassert (VALID=0, READY properly biased); registers assume default reset values; no X/Z propagation. | Zero X-states on bus handshakes; CPU fetch starts at reset vector `0x0000_0000`. |
| **TP-002** | Clock | System / Top | Clock Operation & Edge Synchronization | Run main system clock at nominal frequency (50 MHz); observe synchronous state transitions across all IP clock domains. | Flip-flops update cleanly on rising edges; no race conditions or glitching on handshake nets. | All state machines advance deterministically without setup/hold violations. |
| **TP-003** | Memory | Instruction RAM | Basic Instruction Fetch Access | VeeR IFU fetches sequence of NOPs and jump instructions from Instruction RAM base (`0x0000_0000`). | 64-to-32 IFU adapter splits 64-bit fetch requests into two 32-bit bus reads; instructions returned to core. | Fetched instructions match preloaded binary; pipeline executes without fetch stalls. |
| **TP-004** | Memory | Instruction RAM | Instruction Memory Boundary & Range | Fetch from lowest word (`0x0000_0000`) and highest word (`0x0000_FFFC`); attempt fetch beyond `0x0000_FFFF`. | Legal boundary accesses return valid data; out-of-range fetch results in bus error response. | Boundary addresses return exact data; unmapped fetch flags bus fault. |
| **TP-005** | Memory | Data RAM | Data Memory Read/Write Operations | LSU writes walking-ones, walking-zeros, and pseudorandom 32-bit patterns across Data RAM (`0x0001_0000`). Read back and compare. | Every write pattern is stored accurately; read data matches last written pattern exactly. | 100% data integrity verified with zero mismatches across all byte lanes. |
| **TP-006** | Memory | Data RAM | Data Memory Boundary & Aliasing | Write unique patterns to first word (`0x0001_0000`) and last word (`0x0001_FFFC`). Verify neither aliases into Instruction RAM or UART. | Addresses within Data RAM decode exclusively to M01; accesses do not alter other address spaces. | No cross-talk or address bit masking aliasing into adjacent slots. |
| **TP-007** | Bus | Interconnect | Crossbar Address Decoding | Sweep master transactions targeting base addresses of all 8 subordinate slots (`0x0000_0000` to `0x0002_5000`). | Each address exclusively asserts the single corresponding subordinate select signal `m0X_valid`. | One-hot subordinate selection verified for every mapped address range. |
| **TP-008** | Bus | Interconnect | Single-Beat & Burst Read Handshakes | LSU issues ARLEN=0 (single) and ARLEN>0 (burst) read requests to Data RAM and peripherals. | Interconnect propagates `ARVALID`/`ARREADY`, routes `RDATA`, asserts `RLAST` on terminating beat. | Handshake conforms strictly to AXI4 specification; no data stall or dropped beats. |
| **TP-009** | Bus | Interconnect | Single-Beat Write Handshakes | LSU issues write transactions with varying `WSTRB` byte masks (`4'b0001`, `4'b0011`, `4'b1111`). | Subordinate captures data per strobe mask; asserts `BVALID`/`BRESP = 2'b00` (OKAY) upon completion. | Correct bytes updated; write response properly acknowledged. |
| **TP-010** | Bus | Interconnect | Unmapped Address / Bus Error Handling | Issue read and write transactions to unmapped address holes (e.g., `0x0002_6000`, `0x0003_0000`). | Interconnect default decoder terminates transaction with `SLVERR` (`2'b10`) or `DECERR` (`2'b11`). | System does not hang; VeeR core receives bus error exception. |
| **TP-011** | Peripheral | UART | Register Access & Baud Configuration | Read/write UART divisor latches (`DLL`/`DLM`), `LCR`, and `IER` via UART adapter at `0x0002_0000`. | Registers accept configuration; status registers reflect programmed operational mode. | Readback matches written configuration; adapter correctly handles AW/W timing. |
| **TP-012** | Peripheral | UART | Serial Transmission Verification | Write ASCII string `"RISC-V VeeR SoC OK\n"` to UART Transmit Holding Register (`THR`). | Serializer outputs start bit, 8 data bits (LSB first), stop bit on `uart_txd_o` at configured baud rate. | Decoded serial stream in testbench matches written ASCII characters 100%. |
| **TP-013** | Peripheral | UART | Serial Reception Verification | Testbench drives serial stream into `uart_rxd_i`. Core polls Line Status Register (`LSR.DR`) and reads `RBR`. | UART receiver deserializes frame, places character into RX FIFO, sets Data Ready flag. | Read character matches transmitted byte; RX FIFO empty flag updates. |
| **TP-014** | Peripheral | UART | Back-to-Back & Framing Error Checks | Inject continuous back-to-back bytes and intentional framing errors (corrupted stop bit). | UART captures back-to-back traffic without overrun; flags Framing Error (`LSR.FE`) on malformed frames. | Data stream integrity preserved; error status bit correctly asserts. |
| **TP-015** | Peripheral | Timer | Basic Timer Count & Compare Match | Configure Timer compare register (`0x0002_1008`), enable counter (`0x0002_1000`). | Counter increments on every system clock; asserts match flag and `timer_irq_o` when `counter == compare`. | Match event timing occurs exactly at programmed cycle count. |
| **TP-016** | Peripheral | Timer | Timer Reset, Disable & PWM Output | Disable timer during counting; clear counter; configure PWM period and duty cycle. | Counter stops immediately upon disable; PWM output pin modulates according to duty threshold. | PWM frequency and duty ratio match programmed register values. |
| **TP-017** | Peripheral | GPIO | Direction Control & Output Drive | Set GPIO direction register to all-outputs (`0xFFFFFFFF`); write alternating bit pattern (`0xAAAAAAAA`). | GPIO output pins (`gpio_o`) drive `0xAAAAAAAA`; output enable (`gpio_oe`) asserts high. | Physical pins match register state with zero cycle skew. |
| **TP-018** | Peripheral | GPIO | Input Sampling & Edge Detection | Configure GPIO as inputs; drive testbench stimulus onto `gpio_i`; read GPIO data input register. | Internal synchronizers sample input signals; input register reflects driven pins; edge flags assert. | Sampled values match driven pins; optional GPIO interrupt fires on transition. |
| **TP-019** | Datapath | Packet FIFO | Basic FIFO Write and Read | Packet Source streams 4-word packet into FIFO; read packet from FIFO output interface. | FIFO writes packet on AXI-Stream interface; reads out data preserving beat ordering and `TLAST`. | Received packet words match transmitted words in order; `TLAST` intact. |
| **TP-020** | Datapath | Packet FIFO | Full, Empty & Watermark Flags | Stream packets until FIFO reaches capacity; drain FIFO completely. | `fifo_empty` deasserts on first write; `fifo_full` asserts at depth limit; programmable watermark asserts. | Occupancy flags strictly track number of words present in memory. |
| **TP-021** | Datapath | Packet FIFO | Overflow Detection & Event Signaling | Overfill FIFO by presenting writes while `fifo_full` is high. | FIFO rejects excess beats; asserts `fifo_overflow_o` single-cycle pulse; does not corrupt stored data. | Overflow pulse detected; previously stored packet data remains uncorrupted. |
| **TP-022** | Datapath | Packet FIFO | Backpressure & Flow Control Handshake | Deassert CRC checker input ready (`ready_in = 0`) during streaming; observe FIFO upstream ready. | FIFO absorbs incoming data until full, then deasserts `s_axis_tready` to halt Packet Source. | Zero data loss or duplicated words during backpressure stall. |
| **TP-023** | Datapath | CRC Checker | Known-Good Packet Verification | Stream valid 16-byte packet with precalculated golden IEEE 802.3 CRC-32 checksum. | CRC engine calculates checksum byte-by-byte; compares with received CRC; asserts `crc_pass_o`. | CRC checksum matches golden value; `crc_pass` asserts; `crc_err` remains low. |
| **TP-024** | Datapath | CRC Checker | Corrupted Packet & Error Detection | Stream packet with intentional 1-bit and multi-bit flipped payload errors. | CRC engine calculates mismatching checksum; deasserts `crc_pass_o`; asserts `crc_err_o` pulse. | Corruption detected with 100% certainty; error flag triggers interrupt/counter. |
| **TP-025** | Datapath | CRC Checker | Configuration & Reset Semantics | Read/write CRC control and status registers via AXI4-Lite generic adapter at `0x0002_4000`. | Adapter converts AXI4 transactions to joint AW+W handshakes; CRC registers update properly. | Register read/write confirmed; soft reset clears CRC engine state to `0xFFFFFFFF`. |
| **TP-026** | Datapath | Packet Counter | Basic Packet Event Accounting | Transmit 10 valid packets through the datapath; inspect Packet Counter registers at `0x0002_5000`. | `packet_received` and `packet_processed` event pulses increment respective 32-bit counter registers. | Counter values read `10` via AXI4 read to `0x0002_5008` and `0x0002_500C`. |
| **TP-027** | Datapath | Packet Counter | Error Event Statistics Verification | Inject 3 CRC errors and 2 FIFO overflow events into the datapath. | `crc_error` pulses increment CRC error counter; `fifo_overflow` pulses increment overflow counter. | Register at `0x0002_5010` reads `3`; register at `0x0002_5014` reads `2`. |
| **TP-028** | Datapath | Packet Counter | Counter Control, Clear & Disable | Write `1'b1` to clear bit in control register; disable counter enable bit; apply event pulses. | Counters reset to zero upon clear; counters do not increment while disabled. | Control register functions verified; zero false counts during disabled state. |
| **TP-029** | System | End-to-End | Autonomous Valid Packet Processing | Stream continuous burst of 20 valid packets through datapath with CPU monitoring pipeline. | Packets traverse FIFO $\rightarrow$ CRC $\rightarrow$ Counter; CPU reads status and prints summary over UART. | All 20 packets pass CRC; Packet Counter registers match; UART outputs summary. |
| **TP-030** | System | End-to-End | System Corrupted Packet Handling | Stream mix of 15 valid and 5 corrupted packets. Core handles CRC error interrupts. | CRC errors flagged; error statistics incremented; CPU logs faulty packet indices via UART. | Statistics match exact injection counts; system pipeline recovers automatically. |
| **TP-031** | System | End-to-End | Variable Packet Lengths & High Throughput | Stream randomized packet lengths (4 to 128 words) with minimum inter-packet gap (1 cycle). | Datapath maintains maximum throughput without stall; FIFO handles variable-length packets. | All packets verified; no boundary misalignments or dropped `TLAST` markers. |
| **TP-032** | System | End-to-End | FIFO Overflow System Recovery | Drive burst exceeding FIFO buffer depth; observe overflow pulse, counter increment, and CPU alert. | System detects overflow; drops excess beats cleanly; resumes normal reception once drained. | Overflow counter increments; subsequent valid packets pass CRC without corruption. |
| **TP-033** | System | Stress | Concurrent CPU & Packet Streaming | CPU performs continuous Data RAM and peripheral read/write sweeps while packet stream runs at line rate. | AXI4 crossbar arbitrates between CPU LSU transactions and packet operations without deadlock. | CPU transactions complete with normal latency; packet streaming sustains zero drops. |
| **TP-034** | System | Interrupt | Vectored PIC Interrupt Verification | Trigger each peripheral interrupt (Timer, GPIO, FIFO, CRC, UART, Counter) individually. | PIC captures interrupt; signals VeeR core; core jumps to vector and executes ISR; clears source. | All 6 interrupt lines verified; ISR successfully services and clears each interrupt. |
| **TP-035** | System | Registers | Register Reset & Access Permissions | Read all memory-mapped registers after reset; attempt illegal writes to read-only status registers. | All registers return defined reset values; read-only registers ignore invalid writes without corruption. | 100% compliance with peripheral register specification. |
| **TP-036** | System | Firmware | SoC Bare-Metal Firmware Application Boot | VeeR EL2 core executes complete C application from Instruction RAM; orchestrates entire SoC workflow. | Core boots, initializes hardware, enables interrupts, processes packet stream, writes UART report. | UART outputs `[PASS] ALL TESTS COMPLETED`; simulation terminates cleanly with exit code 0. |

---

## 5. Verification Architecture & Testbench Infrastructure

### 5.1 Testbench Block Diagram (`tb_soc_top.sv`)

```
+---------------------------------------------------------------------------------+
|                               tb_soc_top.sv                                     |
|                                                                                 |
|  +---------------------+   +---------------------+   +---------------------+   |
|  | Clock Generator     |   | Reset Controller    |   | Virtual UART RX     |   |
|  | (50 MHz clk, 100MHz)|   | (Power-on Reset)    |   | Terminal Monitor    |   |
|  +---------------------+   +---------------------+   +---------------------+   |
|                                                                                 |
|  +---------------------------------------------------------------------------+  |
|  | Packet Stimulus Generator & Scoreboard                                    |  |
|  |  - Ethernet-style AXI-Stream packet generation                            |  |
|  |  - Golden IEEE 802.3 CRC-32 calculation engine                            |  |
|  |  - Error injection hooks (payload bit flips, overflow burst generation)   |  |
|  |  - Event counter comparison & scoreboard checker                          |  |
|  +---------------------------------------------------------------------------+  |
|                                      |                                          |
|                                      v                                          |
|  +---------------------------------------------------------------------------+  |
|  |                       Device Under Test (DUT): soc_top.v                  |  |
|  |                                                                           |  |
|  |   [VeeR EL2 Core] <---> [AXI4 3x8 Crossbar] <---> [8 Subordinates]        |  |
|  |          ^                                                ^               |  |
|  |          |                   [PIC IRQs 1..6]              |               |  |
|  |          +------------------------------------------------+               |  |
|  |                                                                           |  |
|  |   [Packet Source] ----> [Packet FIFO] ----> [CRC Checker] ----> [Counter] |  |
|  +---------------------------------------------------------------------------+  |
|                                                                                 |
+---------------------------------------------------------------------------------+
```

### 5.2 Testbench Components
1. **Clock & Reset Driver:** Generates the 50 MHz system clock and synchronous active-low reset pulse.
2. **Firmware Preloader:** Uses `$readmemh` to preload compiled RISC-V ELF binary hex files into Instruction RAM (`u_soc_top.u_imem_ram.mem`).
3. **Packet Stream Agent:** Drives `ext_axis_*` with randomized or deterministic packet sequences; monitors `fifo_s_axis_*` and `crc_axis_*`.
4. **UART Virtual Terminal Monitor:** Deserializes `uart_txd_o` at configured baud rate (e.g. 115200 bps); formats characters and prints real-time console messages directly to the simulation transcript.
5. **Scoreboard & Assertion Engine:**
   - Protocol Assertions (AXI4 valid/ready stability, strobe consistency).
   - Datapath Scoreboard (verifies packet data integrity from input to CRC evaluation).
   - Event Count Checker (verifies `packet_counter_axi` registers against TB event tally).

---

## 6. Software Build & Simulation Execution Flow

### 6.1 Bare-Metal Firmware Compilation Flow
The VeeR EL2 bare-metal firmware is compiled using the standard RISC-V GNU toolchain (`riscv64-unknown-elf-gcc` or `riscv32-unknown-elf-gcc` with `-march=rv32imc -mabi=ilp32`):

```bash
# 1. Compile C sources and assembly startup
riscv32-unknown-elf-gcc -march=rv32imc -mabi=ilp32 -O2 -g \
    -ffreestanding -nostdlib -nostartfiles \
    -T sw/linker.ld sw/crt0.S sw/main.c sw/uart.c sw/timer.c sw/packet_soc.c \
    -o sw/soc_firmware.elf

# 2. Extract disassembly for verification
riscv32-unknown-elf-objdump -d -S sw/soc_firmware.elf > sw/soc_firmware.dis

# 3. Generate Verilog memory hex image
riscv32-unknown-elf-objcopy -O verilog --verilog-data-width=4 \
    sw/soc_firmware.elf sw/firmware.hex
```

### 6.2 VCS Compilation & Execution Command

```bash
# Set Synopsys VCS Environment
export VCS_HOME="/home/student/snps_tools_target/vcs/U-2023.03"
export PATH="$VCS_HOME/bin:$PATH"
export SNPSLMD_LICENSE_FILE="27021@14.139.1.126"
export LM_LICENSE_FILE="27021@14.139.1.126"
export RV_ROOT="/home/student/Documents/HONOURS_316/316/soc_project_packet_buffering/rtl/RISC-V-VeeR-EL2"

# Compile and Elaborate Top-Level Simulation
vcs -full64 -sverilog +define+RV_OPENSOURCE +define+RV_BUILD_AXI4 \
    +incdir+$RV_ROOT/design/lib \
    +incdir+$RV_ROOT/design/include \
    +incdir+$RV_ROOT/snapshots/default \
    +incdir+$RV_ROOT/testbench \
    +incdir+rtl/wrappers \
    +incdir+rtl/IPs/timer \
    +incdir+rtl/IPs/gpio \
    +incdir+rtl/IPs/fifo \
    +incdir+rtl/IPs/crc \
    +incdir+rtl/IPs/UART_IP/src/include \
    $RV_ROOT/snapshots/default/common_defines.vh \
    $RV_ROOT/design/include/el2_def.sv \
    $RV_ROOT/snapshots/default/el2_pdef.vh \
    -f $RV_ROOT/testbench/flist \
    rtl/wrappers/veer_lsu_axi64_to_axi32_wrapper.v \
    rtl/wrappers/veer_ifu_axi64_to_axi32_wrapper.v \
    rtl/cpu/veer_cpu_subsystem.sv \
    rtl/adapters/arbiter.v \
    rtl/cpu/priority_encoder.v \
    rtl/interconnect/axi_interconnect.v \
    rtl/interconnect/axi_interconnect_wrap_3x8.v \
    rtl/adapters/axi4_to_axi4lite_uart_adapter.v \
    rtl/adapters/axi4_to_axi4lite_generic_adapter.v \
    rtl/IPs/axi_ram/axi_ram.v \
    rtl/IPs/timer/timer_core.v \
    rtl/IPs/timer/timer_axi4lite.v \
    rtl/IPs/timer/timer_top.v \
    rtl/IPs/gpio/gpio_core.v \
    rtl/IPs/gpio/gpio_axi4lite.v \
    rtl/IPs/gpio/gpio_top.v \
    rtl/IPs/fifo/fifo_mem.v \
    rtl/IPs/fifo/sync_ptr.v \
    rtl/IPs/fifo/fifo_diag.v \
    rtl/IPs/fifo/wr_domain.v \
    rtl/IPs/fifo/rd_domain.v \
    rtl/IPs/fifo/async_fifo_top.v \
    rtl/IPs/fifo/fifo_axi4lite_slave.v \
    rtl/IPs/fifo/packet_fifo_top.v \
    rtl/IPs/crc/crc32_engine.v \
    rtl/IPs/crc/crc_checker.v \
    rtl/IPs/crc/crc_axi4lite_slave.v \
    rtl/IPs/crc/crc_top.v \
    rtl/IPs/UART_IP/src/rtl/axi_internal_fifo.v \
    rtl/IPs/UART_IP/src/rtl/uart_controller.v \
    rtl/IPs/UART_IP/src/rtl/uart_parity_bit_compute.v \
    rtl/IPs/UART_IP/src/rtl/uart_receiver.v \
    rtl/IPs/UART_IP/src/rtl/uart_transmitter.v \
    rtl/IPs/UART_IP/src/rtl/axi_uart_top.v \
    rtl/packet_counter_axi.v \
    rtl/IPs/packet_source/packet_source.v \
    rtl/soc_top.v \
    -top soc_top \
    -timescale=1ns/10ps -o simv_soc_top -l compile_soc_top.log

# Run Simulation
./simv_soc_top +vcs+finish+5000000 -l simulation.log
```

---

## 7. Pass / Fail Criteria & Sign-Off Checklist

A test run or regression suite is deemed **PASSED** if and only if all of the following conditions are met:
1. **Zero Bus Deadlocks or Hangs:** All AXI4 transactions conclude with valid ready/valid handshakes within a 1,000-cycle timeout window.
2. **Memory Data Integrity:** Read transactions from Data RAM match written patterns with 100% bitwise equality.
3. **Error Detection Coverage:** 100% of injected CRC errors and FIFO overflow conditions are detected by hardware engines and registered in the Packet Counter.
4. **Counter Consistency:** Hardware counter values in M07 match the testbench scoreboard event tally with 0 discrepancy.
5. **Clean Firmware Execution:** The VeeR EL2 core executes to completion without unhandled traps, outputs `[PASS] ALL TESTS COMPLETED` over UART, and writes the golden signature `0xCAFEF00D` to the test termination register.
