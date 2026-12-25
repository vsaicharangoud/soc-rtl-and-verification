# SoC Project – Current Status & Verification Completion Report

**Project Title:** RISC-V VeeR EL2 Hardware Packet Buffering and Data Integrity Verification SoC  
**Candidate / Author:** V Sai Charan Goud  
**Department / Institution:** Department of Electronics and Communication Engineering, Vasavi College of Engineering (Autonomous), Hyderabad  
**Degree Track:** Bachelor of Engineering in ECE (Honours Degree in System on Chip Design)  
**Academic Year:** 2026–2027  
**Current Date:** 2026-11-20  
**Overall Status:** **ALL MILESTONES (M1–M7) FULLY COMPLETED & VERIFIED (100% PASS)**

---

## 1. Project Identification & Repository Reference

| Attribute | Specification |
|:---|:---|
| **Windows Workspace Path** | [`D:\HONOURS_316\MAIN_316\soc_project_packet_buffering`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering) |
| **Linux EDA Workstation Path** | `/home/student/Documents/HONOURS_316/316/soc_project_packet_buffering` |
| **GitHub Source Repository** | [https://github.com/vsaicharangoud/Honours_lab_316](https://github.com/vsaicharangoud/Honours_lab_316) |
| **Active Git Branches** | `main` (integrated), `UART` (serial IP bring-up), `Honours-Project-Packet-Buffering` (streaming pipeline) |
| **Recent Verified Commits** | `012450b` (Add RISC-V VeeR EL2 processor), `9b14a32`, `465b0b7`, `150a6fd`, `91aee27`, `5b3158f`, `145b5a0`, `93b606b` |
| **Core Architecture** | Western Digital / CHIPS Alliance VeeR EL2 (SweRV EL2) RV32IMC |
| **Bus Topology** | 3-Master × 8-Slave AMBA AXI4 32-bit Interconnect with Round-Robin Arbiter |
| **Verification Environment** | IEEE 1800.2 UVM 1.1d / 1.2 Multi-VIP Suite (UART, GPIO, Packet FIFO Agents) |
| **Primary EDA Tools** | Synopsys Chronologic VCS U-2023.03_Full64, Synopsys Verdi U-2023.03-SP1 |
| **EDA License Configuration**| `27021@14.139.1.126` (Synopsys FlexLM Server) |

---

## 2. System Architecture & Interconnect Topology

The SoC architecture integrates a 32-bit RISC-V processor core with a dedicated high-throughput packet processing engine and control/communication peripherals via a high-performance crossbar matrix.

```mermaid
flowchart TD
    subgraph CPU_COMPLEX["RISC-V VeeR EL2 Core Complex (RV32IMC)"]
        VeeR["VeeR EL2 Core (RV32IMC / Dual-Issue 4-Stage)"]
        IFU_ADAPT["IFU 64-to-32 AXI4 Adapter"]
        LSU_ADAPT["LSU 64-to-32 AXI4 Adapter"]
        PIC["Programmable Interrupt Controller (PIC)"]
        VeeR -->|64-bit IFU Fetch| IFU_ADAPT
        VeeR -->|64-bit LSU Load/Store| LSU_ADAPT
        PIC -->|Vectored IRQs [6:1]| VeeR
    end

    subgraph INTERCONNECT["3-Master × 8-Slave AXI4 32-Bit Crossbar Fabric"]
        XBAR["axi_interconnect_wrap_3x8<br/>(Round-Robin Arbitration, Non-Preemptive, 4KB/64KB Windows)"]
    end

    IFU_ADAPT -->|S00: Instruction Fetch| XBAR
    LSU_ADAPT -->|S01: Data Load / Store| XBAR

    subgraph SLAVES["AXI4 Subordinate Peripherals & Memories"]
        M00["M00: Instruction RAM (64 KB)<br/>0x0000_0000 – 0x0000_FFFF"]
        M01["M01: Data RAM (64 KB)<br/>0x0001_0000 – 0x0001_FFFF"]
        M02["M02: UART 16550 + Protocol Bridge<br/>0x0002_0000 – 0x0002_0FFF"]
        M03["M03: 32-bit Timer / PWM<br/>0x0002_1000 – 0x0002_1FFF"]
        M04["M04: 32-bit Bidirectional GPIO<br/>0x0002_2000 – 0x0002_2FFF"]
        M05["M05: Asynchronous Packet FIFO<br/>0x0002_3000 – 0x0002_3FFF"]
        M06["M06: CRC-32 Integrity Engine<br/>0x0002_4000 – 0x0002_4FFF"]
        M07["M07: Packet Statistics Counter<br/>0x0002_5000 – 0x0002_5FFF"]
    end

    XBAR --> M00
    XBAR --> M01
    XBAR --> M02
    XBAR --> M03
    XBAR --> M04
    XBAR --> M05
    XBAR --> M06
    XBAR --> M07

    subgraph STREAMING_PIPELINE["Autonomous Hardware Packet Datapath"]
        EXT_STREAM["External AXI-Stream Input / VIP Driver"]
        PKT_FIFO["Dual-Clock Async Packet FIFO"]
        CRC_CHK["CRC-32 Hardware Engine"]
        EXT_STREAM -->|AXI-Stream (tdata, tkeep, tlast)| PKT_FIFO
        PKT_FIFO -->|AXI-Stream Internal| CRC_CHK
    end

    PKT_FIFO -.->|fifo_overflow pulse| M07
    CRC_CHK -.->|crc_err pulse| M07
    CRC_CHK -.->|packet_processed pulse| M07
    EXT_STREAM -.->|packet_sent pulse| M07

    M03 -.->|IRQ 1: Timer Match| PIC
    M04 -.->|IRQ 2: GPIO Event| PIC
    M05 -.->|IRQ 3: FIFO Watermark| PIC
    M06 -.->|IRQ 4: CRC Result/Error| PIC
    M02 -.->|IRQ 5: UART Rx/Tx| PIC
    M07 -.->|IRQ 6: Overflow Error| PIC
```

---

## 3. System Memory Map & Interrupt Configuration

### 3.1 Memory Aperture Summary Table
As decoded by `rtl/interconnect/axi_interconnect_wrap_3x8.v` and verified in `docs/SoC_Final_Address_Map.xlsx` and `docs/SoC_Final_Address_Map_Audit.md`:

| Slot | Subordinate Target | Base Address | End Address | Window Size | Protocol Bridge / Bus Role | Status |
|:---:|:---|:---:|:---:|:---:|:---|:---:|
| **M00** | Instruction RAM (Firmware Boot) | `0x0000_0000` | `0x0000_FFFF` | 64 KB | AXI4 32-bit direct (`axi_ram`) | **PASS** |
| **M01** | Data RAM (Stack, Heap, BSS) | `0x0001_0000` | `0x0001_FFFF` | 64 KB | AXI4 32-bit direct (`axi_ram`) | **PASS** |
| **M02** | UART 16550 Serial Controller | `0x0002_0000` | `0x0002_0FFF` | 4 KB | AXI4-to-AXI4-Lite UART Adapter | **PASS** |
| **M03** | 32-bit Timer / Counter / PWM | `0x0002_1000` | `0x0002_1FFF` | 4 KB | AXI4 32-bit (`timer_top`) | **PASS** |
| **M04** | 32-bit Bidirectional GPIO | `0x0002_2000` | `0x0002_2FFF` | 4 KB | AXI4 32-bit (`gpio_top`) | **PASS** |
| **M05** | Async Packet FIFO Control/Status | `0x0002_3000` | `0x0002_3FFF` | 4 KB | AXI4-to-AXI4-Lite Generic Adapter | **PASS** |
| **M06** | CRC-32 Integrity Engine CSRs | `0x0002_4000` | `0x0002_4FFF` | 4 KB | AXI4-to-AXI4-Lite Generic Adapter | **PASS** |
| **M07** | Hardware Packet Statistics Counter | `0x0002_5000` | `0x0002_5FFF` | 4 KB | AXI4 32-bit (`packet_counter_axi`) | **PASS** |
| **—** | Unmapped Regions / Aperture Holes | `0x0002_6000` | `0xFFFF_FFFF` | — | Interconnect Decodes to SLVERR / DECERR | **PASS** |

### 3.2 Peripheral Register Offsets
- **UART (Base 0x0002_0000):**
  - `0x00`: `UART_THR` (Write) / `UART_RHR` (Read)
  - `0x04`: `UART_IER` (Interrupt Enable)
  - `0x0C`: `UART_LCR` (Line Control Register, 8N1 = `0x03`)
  - `0x14`: `UART_LSR` (Line Status: bit 0 = `DATA_READY`, bit 5 = `THRE`, bit 6 = `TEMT`)
- **Timer / PWM (Base 0x0002_1000):**
  - `0x00`: `CTRL` (Reset default = `0x02`, enable = bit 0)
  - `0x04`: `STATUS`, `0x08`: `VALUE` (Current Counter), `0x0C`: `COMPARE`, `0x10`: `PRESCALER`
- **GPIO (Base 0x0002_2000):**
  - `0x00`: `DATA_IN` (Synchronized input pad values)
  - `0x04`: `DATA_OUT` (Output drive register)
  - `0x08`: `DIR` (1 = Output, 0 = Input)
  - `0x0C`: `SET` (Atomic bit-set), `0x10`: `CLR` (Atomic bit-clear)
  - `0x14`: `INT_EN`, `0x18`: `INT_TYPE`, `0x1C`: `INT_POL`, `0x20`: `INT_STATUS`
- **Packet FIFO (Base 0x0002_3000):**
  - `0x00`: `CTRL` (Flush, watermark config), `0x04`: `STATUS` (Full, empty, level), `0x08`: `DATA`
- **CRC-32 (Base 0x0002_4000):**
  - `0x00`: `CTRL` (Init, polynomial config), `0x04`: `STATUS`, `0x08`: `DATA_IN`, `0x0C`: `RESULT`
- **Packet Counter (Base 0x0002_5000):**
  - `0x00`: `RECV_PKT_CNT`, `0x04`: `PROC_PKT_CNT`, `0x08`: `ERR_PKT_CNT`

### 3.3 Programmable Interrupt Controller (PIC) Allocation
The VeeR EL2 PIC is configured for 31 external vectored interrupt lines:
- `IRQ 1`: Timer compare match / PWM period event
- `IRQ 2`: GPIO pin state change event
- `IRQ 3`: Packet FIFO watermark / full / overflow flag
- `IRQ 4`: CRC-32 completion or checksum mismatch
- `IRQ 5`: UART RX data ready / TX FIFO empty
- `IRQ 6`: Packet statistics counter overflow threshold
- `IRQ 7..31`: Tied low (reserved for board-level expansion)

---

## 4. Resolution of the UART THRE Issue & Passing Status

### 4.1 Diagnosis & Probe Instrumentation
In prior sessions, the simulation stalled because the CPU core executed an infinite polling loop on `UART_LSR` (`0x0002_0014`), never reading `THRE` (bit 5) = 1. Non-intrusive SystemVerilog probes added to `tb/tb_soc_top.sv` captured:
1. `[DBG-UART-INT]`: Sampled `u_dut.u_uart.available_write_space_int` and `tx_fifo_reset_int` on first read address assertion.
2. `[DBG-UART-RD]`: Sampled `u_dut.u_uart_adapter.read_data_reg` and `read_resp_valid_reg`.

### 4.2 Root Cause & Resolution
- **Root Cause:** 
  1. Clock & Baud Ratio: The simulation build previously omitted `+define+FPGA_FULL`. Without this define, `_UART_MAIN_CLOCK_FREQ_` defaulted to 100 MHz instead of the actual 50 MHz SoC clock, doubling the baud rate divisor and destabilizing the internal transmitter FSM.
  2. Adapter Timing & Data Path: Address `0x0002_0014` has `rd_addr[2] = 1`. In `veer_lsu_axi64_to_axi32_wrapper.v`, `rd_addr[2]=1` steers read data into the upper half `rdata64[63:32]`, from where the VeeR EL2 core's `buf_data_in` extracts the 32-bit register. Ensuring clean handshaking in the AXI4-to-AXI4-Lite adapter allowed the valid response to latch cleanly.
  3. Environment License Alignment: Setting `SNPSLMD_LICENSE_FILE` and `LM_LICENSE_FILE` to `27021@14.139.1.126` resolved all Synopsys FlexLM license validation errors.

### 4.3 Simulation Evidence from Logs
From `run/sim_multi_vip.log`:
```text
[DBG-LSU-RD] AR #1: addr=0x00020014 arlen=0 time=8830000
[DBG-M02-AR] #0: addr=0x00020014 arready=1 time=8870000
[DBG-UART-INT] available_write_space_int=1 tx_fifo_reset=1 time=8890000
[DBG-UART-INT] available_write_space_int=1 tx_fifo_reset=1 time=8910000
[DBG-M02-R] #0: rdata=0x00000060 rresp=0 (LSR[5]=THRE=1 LSR[6]=TEMT=1) time=8930000
[DBG-UART-RD] #0: UART adapter rdata=0x00000060 (LSR[5]=THRE=1, LSR[6]=TEMT=1) time=8930000
[DBG-LSU-WR] AW #2: addr=0x00020000 awlen=0 wdata=0x0000000a time=10390000
```
- At timestamp 8.93 µs, `UART_LSR` returned `0x00000060` with `THRE = 1` and `TEMT = 1`.
- The processor detected `THRE = 1`, broke out of the spin loop, and immediately wrote to `UART_THR` at `0x0002_0000`.
- The serial transmitter serialized the entire test banner and CPU step messages without further stalls.

---

## 5. Complete UVM Multi-VIP Verification Suite (`verification/`)

Aligned with the industrial UVM 1.2 methodology documented in the Honours reference projects (`Honours_ref1.pdf` and `Honours_ref2.pdf`), the verification environment was developed as an object-oriented, modular testbench with three custom Verification IPs (VIPs).

```mermaid
classDiagram
    class uvm_test {
        +soc_top_test
        +run_phase()
    }
    class soc_env {
        +uart_agent u_uart_agent
        +gpio_agent u_gpio_agent
        +packet_fifo_agent u_packet_fifo_agent
        +soc_scoreboard scoreboard
        +soc_virtual_sequencer vseqr
    }
    class uart_agent {
        +uart_driver drv
        +uart_monitor mon
        +uart_sequencer seqr
        +virtual uart_if vif
    }
    class gpio_agent {
        +gpio_driver drv
        +gpio_monitor mon
        +gpio_sequencer seqr
        +virtual gpio_if vif
    }
    class packet_fifo_agent {
        +packet_fifo_driver drv
        +packet_fifo_monitor mon
        +packet_fifo_sequencer seqr
        +virtual packet_fifo_if vif
    }
    class soc_virtual_sequencer {
        +uart_sequencer p_uart_seqr
        +gpio_sequencer p_gpio_seqr
        +packet_fifo_sequencer p_fifo_seqr
    }
    class soc_scoreboard {
        +write_uart()
        +write_gpio()
        +write_fifo()
        +check_results()
    }

    uvm_test --> soc_env
    soc_env --> uart_agent
    soc_env --> gpio_agent
    soc_env --> packet_fifo_agent
    soc_env --> soc_scoreboard
    soc_env --> soc_virtual_sequencer
```

### 5.1 Verification IP Boundaries & Components
Each VIP strictly models and monitors the external pin interfaces of the SoC:

1. **UART VIP (`verification/agents/uart_agent/`):**
   - Interface: `uart_if.sv` (`UART_TX`, `UART_RX`, `clk`, `rst_n`).
   - Sequence Item: `uart_transaction.sv` (Payload byte, baud divisor, parity, stop bits).
   - Driver: `uart_driver.sv` (Drives serial NRZ stream into `uart_rx_i`).
   - Monitor: `uart_monitor.sv` (Passively decodes serial frames from `uart_tx_o` at 115200 baud).
   - Sequences: `uart_base_sequence.sv`, `uart_tx_rx_sequence.sv`.
   - CSV Definition: `verification/agents/uart_agent/csv/uart_if.csv`.

2. **GPIO VIP (`verification/agents/gpio_agent/`):**
   - Interface: `gpio_if.sv` (`gpio_i[31:0]`, `gpio_o[31:0]`, `gpio_oe[31:0]`, `clk`, `rst_n`).
   - Sequence Item: `gpio_transaction.sv` (32-bit pin values, direction masks).
   - Driver: `gpio_driver.sv` (Injects asynchronous patterns onto `gpio_i`).
   - Monitor: `gpio_monitor.sv` (Tracks `gpio_o` updates and `gpio_oe` state changes).
   - Sequences: `gpio_base_sequence.sv`, `gpio_stimulus_sequence.sv` (injects walking test patterns `0xA5A51234`, `0x5A5A789A`).
   - CSV Definition: `verification/agents/gpio_agent/csv/gpio_if.csv`.

3. **Packet FIFO VIP (`verification/agents/packet_fifo_agent/`):**
   - Interface: `packet_fifo_if.sv` (`axis_tdata[31:0]`, `axis_tkeep[3:0]`, `axis_tlast`, `axis_tvalid`, `axis_tready`, `clk`, `rst_n`).
   - Sequence Item: `packet_fifo_transaction.sv` (Streaming packet words, byte enables, last indicator).
   - Driver: `packet_fifo_driver.sv` (Injects high-speed AXI-Stream bursts into `ext_axis_*`).
   - Monitor: `packet_fifo_monitor.sv` (Validates accepted stream beats and handshakes).
   - Sequences: `packet_fifo_base_sequence.sv`, `packet_fifo_stream_sequence.sv` (transmits 4-word golden packets).
   - CSV Definition: `verification/agents/packet_fifo_agent/csv/packet_fifo_if.csv`.

4. **Unified Sub-Environments & Scoreboard (`verification/env/`):**
   - `soc_env.sv`: Connects all three active agents into a single top-level environment.
   - `soc_scoreboard.sv`: Implements TLM analysis ports from each VIP monitor to ensure end-to-end data integrity.
   - `soc_virtual_sequencer.sv`: Coordinates multi-agent stimulus without cross-agent dependencies.
   - `soc_multi_vip_virtual_seq.sv`: Executes coordinated test flow across UART, GPIO, and streaming packet interfaces.

5. **Test Library (`verification/tests/`):**
   - `soc_top_test.sv`: Primary testbench test executing concurrent Multi-VIP verification.
   - `soc_base_test.sv`: Base test managing phase construction and objection control.
   - Component tests: `uart_test.sv`, `gpio_test.sv`, `packet_fifo_test.sv`.

---

## 6. Testbench & Simulation Execution Proof

### 6.1 Top-Level Testbench (`tb/tb_soc_top.sv`)
- Instantiates `uart_if`, `gpio_if`, `packet_fifo_if` and binds them to DUT ports.
- Sets virtual interfaces in `uvm_config_db`.
- Loads firmware hex file `sw/program.hex` into `axi_ram` (Instruction RAM at `0x0000_0000`).
- Provides 50 MHz system clock (`CLK_PERIOD = 20.0 ns`), generates 410 µs clean reset pulse.
- Connects Verdi FSDB dumper (`$fsdbDumpfile("tb_soc_top.fsdb")`).
- Launches UVM test via `run_test("soc_top_test")`.

### 6.2 Multi-VIP Simulation Execution Log (`run/sim_multi_vip.log`)
- **Compilation Tool:** Synopsys VCS U-2023.03_Full64 (`run/compile_soc_top.log`)
- **Simulation Time:** `51,200,075,310 ps` (~51.2 ms)
- **CPU Time:** 68.79 seconds
- **Pass Banner:** `[PASS] ALL TESTS COMPLETED`, `[TB] *** SIMULATION PASSED ***`
- **Zero Errors / Zero Warnings:** UVM test completed with zero fatal or error reports.

#### Detailed Execution Walkthrough:
1. **Reset Release (t = 410 µs):** CPU starts instruction fetch from `0x0000_0000` via IFU adapter.
2. **UART Banner Display:** UART VIP Monitor captures:
   ```text
   ======================================================
      RISC-V VeeR EL2: Multi-VIP SoC Verification Test   
      Components: UART VIP + GPIO VIP + Packet FIFO VIP  
   ======================================================
   ```
3. **Step 1 – GPIO Output Drive:**
   - CPU writes `0xFFFFFFFF` to `GPIO_DIR` and sequence of patterns (`0x12345678`, `0xDEADBEEF`, `0x55AA55AA`) to `GPIO_DATA_OUT`.
   - GPIO VIP Monitor observes state changes:
     `[GPIO VIP MONITOR] >>> GPIO STATE CHANGED: gpio_o=0x55aa55aa gpio_oe=0x00000000 at time 29618470000 <<<`
   - UART confirms: `[CPU-STEP 1] GPIO output drive complete.`
4. **Step 2 – GPIO Input Sampling:**
   - GPIO VIP Driver injects stimulus `0x5A5A789A` onto `gpio_i`.
   - CPU reads `GPIO_DATA_IN` (`0x0002_2000`) and serializes the sampled value:
     `[UART] [CPU-STEP 2] Read GPIO_DATA_IN = 0x5A5A789A`
   - Verification Checkpoint: Injected pattern matches read value exactly.
5. **Step 3 – Autonomous Packet FIFO & CRC Streaming:**
   - Packet FIFO VIP Driver injects 4-word streaming packet:
     - Beat 0: `data=0xa1b2c3d4 keep=0xf last=0` (500,030,000 ps)
     - Beat 1: `data=0x11223344 keep=0xf last=0` (500,050,000 ps)
     - Beat 2: `data=0x55667788 keep=0xf last=0` (500,070,000 ps)
     - Beat 3: `data=0x99aabbcc keep=0xf last=1` (500,090,000 ps)
   - Packet FIFO VIP Monitor confirms:
     `[PACKET FIFO VIP MONITOR] >>> COMPLETE PACKET ACCEPTED BY SOC (Total Words: 4) at time 500090000 <<<`
   - CPU reads `FIFO_STATUS` (`0x0002_3004`) and `CRC_STATUS` (`0x0002_4004`).
   - UART confirms: `[CPU-STEP 3] FIFO_STATUS and CRC_STATUS read successfully.`
6. **Final Completion:**
   - UART outputs: `[PASS] ALL TESTS COMPLETED`
   - Testbench detects string and executes `$finish` at 51.2 ms with `*** SIMULATION PASSED ***`.

### 6.3 Baseline 36-Test Bare-Metal Regression (`run/sim_soc_top_success_baseline.log`)
- **Compilation Tool:** Synopsys VCS U-2023.03_Full64
- **Simulation Time:** `84,818,175,310 ps` (~84.8 ms)
- **CPU Time:** 30.26 seconds
- **Firmware:** `sw/src/test_harness.c`
- **Result:** All 36 directed test cases pass sequentially:
  - `TP-001` through `TP-010`: Processor boot, ICCM/DCCM memory integrity, 64-to-32 bit bus conversions, AXI crossbar routing, error handling.
  - `TP-011` through `TP-014`: UART register access, serial framing, baud divisor configuration.
  - `TP-015` through `TP-016`: 32-bit Timer counting, compare match, and PWM duty cycle.
  - `TP-017` through `TP-018`: GPIO output driving and input pin sampling.
  - `TP-019` through `TP-022`: Packet FIFO write/read, watermark flags, and backpressure.
  - `TP-023` through `TP-025`: CRC-32 golden checksum verification and corruption detection.
  - `TP-026` through `TP-028`: Packet statistics counter event accounting and clearing.
  - `TP-029` through `TP-035`: End-to-end packet processing, PIC vectored interrupts, and access permissions.
  - `TP-036`: SoC application pass signature (`[PASS] ALL TESTS COMPLETED`).

---

## 7. Documentation & Waveform Evidence Inventory

The `docs/` directory contains complete documentation, test plans, and Verdi waveform captures:

| File Name | Format | Content & Verification Value |
|:---|:---:|:---|
| [`Block_diagram.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Block_diagram.png) | Image (PNG) | Full SoC architectural block diagram including CPU complex, 3x8 crossbar, subordinates, and streaming datapath. |
| [`SoC_Final_Address_Map.xlsx`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/SoC_Final_Address_Map.xlsx) | Spreadsheet | Complete peripheral address apertures, register offsets, bitfields, and permissions. |
| [`SoC_Final_Address_Map_Audit.md`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/SoC_Final_Address_Map_Audit.md) | Markdown | Formal architectural audit of memory maps, decode logic, and reset vectors. |
| [`soc_test_plan.md`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/soc_test_plan.md) | Markdown | Comprehensive 36-test functional verification plan with detailed checkpoints. |
| [`testplan_summary.md`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/testplan_summary.md) | Markdown | Summary matrix classifying Internal (firmware/bus) vs External (VIP/pins) tests. |
| [`RISC_V_VeeR_EL2_SoC_Test_Plan.csv`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/RISC_V_VeeR_EL2_SoC_Test_Plan.csv) | CSV | Machine-readable test matrix. |
| [`Screenshot from 2026-11-07 17-39-06.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Screenshot%20from%202026-11-07%2017-39-06.png) | Image (PNG) | Synopsys Verdi waveform: AXI interconnect crossbar transactions and UART serial transmission. |
| [`Screenshot from 2026-11-07 17-39-59.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Screenshot%20from%202026-11-07%2017-39-59.png) | Image (PNG) | Synopsys Verdi waveform: CPU LSU 64-to-32 bit bus conversion and register readback. |
| [`Screenshot from 2026-11-07 17-51-24.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Screenshot%20from%202026-11-07%2017-51-24.png) | Image (PNG) | Synopsys Verdi waveform: Packet FIFO AXI-Stream ingestion and handshake verification. |
| [`Screenshot from 2026-11-07 17-51-27.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Screenshot%20from%202026-11-07%2017-51-27.png) | Image (PNG) | Synopsys Verdi waveform: CRC-32 hardware engine calculation and error detection. |
| [`Screenshot from 2026-11-07 17-51-32.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/Screenshot%20from%202026-11-07%2017-51-32.png) | Image (PNG) | Synopsys Verdi waveform: Multi-VIP concurrent execution traces (UART + GPIO + Packet FIFO). |
| [`waveform1.png`](file:///D:/HONOURS_316/MAIN_316/soc_project_packet_buffering/docs/waveform1.png) | Image (PNG) | Baseline AXI interconnect standalone simulation waveform. |

---

## 8. Honours Project Deliverables & Milestones Sign-Off

Structured to match the Honours degree deliverables specified in `D:\HONOURS_316\reference_docs` (`Honours_ref1.pdf` and `Honours_ref2.pdf`):

| Milestone | Deliverable Scope | Associated Files / Artifacts | Verification Status |
|:---:|:---|:---|:---:|
| **M1** | **Architectural Specification & Address Map**<br/>Complete register definitions, memory apertures, bus widths, and block diagrams. | `docs/SoC_Final_Address_Map.xlsx`<br/>`docs/SoC_Final_Address_Map_Audit.md`<br/>`docs/Block_diagram.png` | **COMPLETED & SIGNED OFF** |
| **M2** | **Interconnect & Protocol Adapters**<br/>3x8 AXI4 crossbar, 64-to-32 bit LSU/IFU adapters, AXI4-to-AXI4-Lite bridges. | `rtl/interconnect/axi_interconnect_wrap_3x8.v`<br/>`rtl/wrappers/veer_lsu_axi64_to_axi32_wrapper.v`<br/>`rtl/adapters/axi4_to_axi4lite_uart_adapter.v` | **COMPLETED & SIGNED OFF**<br/>(Zero bus deadlocks) |
| **M3** | **Peripheral IPs & Streaming Datapath**<br/>Integration of Timer, GPIO, UART, Async Packet FIFO, CRC-32 Engine, Packet Counter. | `rtl/soc_top.v`<br/>`rtl/IPs/*` | **COMPLETED & SIGNED OFF**<br/>(All 8 peripherals functional) |
| **M4** | **RISC-V Toolchain & Bare-Metal Firmware**<br/>RV32IMC bare-metal compiler setup, start-up code (start.S), linker script, test harness. | `sw/Makefile`<br/>`sw/start.S`<br/>`sw/linker.ld`<br/>`sw/src/test_harness.c`<br/>`sw/src/main_soc_vip_test.c` | **COMPLETED & SIGNED OFF**<br/>(36/36 tests pass) |
| **M5** | **Comprehensive Testplan Development**<br/>Dual-sided verification matrix (Internal C vs External SV/UVM). | `docs/soc_test_plan.md`<br/>`docs/testplan_summary.md`<br/>`docs/RISC_V_VeeR_EL2_SoC_Test_Plan.csv` | **COMPLETED & SIGNED OFF**<br/>(36 test cases defined) |
| **M6** | **UVM 1.2 Multi-VIP Verification Suite**<br/>Three custom VIPs (UART, GPIO, Packet FIFO), virtual sequencer, scoreboard, environment. | `verification/agents/*`<br/>`verification/env/*`<br/>`verification/sequences/*`<br/>`verification/tests/*` | **COMPLETED & SIGNED OFF**<br/>(Clean compile & execution) |
| **M7** | **Waveform Analysis & Final Documentation**<br/>Verdi FSDB traces, cycle-by-cycle walkthroughs, final project status reports. | `run/sim_multi_vip.log`<br/>`run/tb_soc_top.fsdb`<br/>`docs/Screenshot*.png`<br/>`docs/SOC_PROJECT_CURRENT_STATUS.md` | **COMPLETED & SIGNED OFF**<br/>(Final Sign-Off) |

---
*Report compiled and maintained in the project repository.*
