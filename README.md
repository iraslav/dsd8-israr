# DSD-8: 8-Bit Harvard Microprocessor with Integrated UART

| Project detail | Information |
|---|---|
| **Course** | Digital System Design (Senior Undergraduate Elective), End-of-Semester Design Project |
| **University** | Sukkur IBA University |
| **Instructor** | Dr. Asim Samejo |
| **Team** | **TeamIsrar** |

## How to Read This Report

This README is arranged as a design report. It first introduces the project and the complete processor architecture. The instruction set architecture (ISA) is then explained before any timing diagram, so every instruction in a waveform can be decoded by the reader.

After the ISA, the CPU baseline and timing waveforms establish how instructions execute. The UART chapters then move from hardware concepts to the Verilog implementation and CPU integration. Section 6.8 identifies the hex programs used by the CPU and UART testbenches; later chapters explain how to run those tests, inspect their waveforms, and understand the recorded results.

> **Reading convention:** every technical figure has a numbered caption. The text before a figure identifies what to inspect; the text after it explains what the figure proves.

## Contents

1. [Introduction](#1-introduction)
2. [Development Process](#2-development-process)
3. [Whole Project Architecture](#3-whole-project-architecture)
4. [Instruction Set Architecture (ISA)](#4-instruction-set-architecture-isa)
5. [Baseline CPU and First Timing Waveform](#5-baseline-cpu-and-first-timing-waveform)
   5.3. [Clock-Level Interpretation](#53-clock-level-interpretation-of-a-baseline-instruction)
6. [UART Hardware Design](#6-uart-hardware-design)
   6.1.1. [Industrial UART Context](#611-industrial-uart-context)
7. [UART Verilog Code Explanation](#7-uart-verilog-code-explanation)
8. [UART Timing and CPU Integration](#8-uart-timing-and-cpu-integration)
9. [Verification and Testbenches](#9-verification-and-testbenches)
10. [Commercial Comparison: DSD-8 UART vs 16550 UART](#10-commercial-comparison-dsd-8-uart-vs-16550-uart)
11. [Project Specification Summary](#11-project-specification-summary)
12. [Repository, Tools, and Running the Project](#12-repository-tools-and-running-the-project)
    12.5. [Yosys Synthesis](#125-yosys-synthesis)
    12.6. [OpenLane ASIC Staging and CI Verification](#126-openlane-asic-staging-and-ci-verification)
    12.7. [Quartus FPGA Compilation and Timing](#127-quartus-fpga-compilation-and-timing)
    12.8. [Quartus Top-Level Comparison: CPU, UART, and AXI4-Lite](#128-quartus-top-level-comparison-cpu-uart-and-axi4-lite)
13. [Results and Known Limitations](#13-results-and-known-limitations)
14. [Troubleshooting](#14-troubleshooting)
15. [Credits](#15-credits)
16. [Project Video](#16-project-video)
17. [Project Simulator](https://tight-mountain-6c2c.amirchachar239.workers.dev/)

> **Source location:** this README belongs in the project root, beside `rtl/`, `tests/`, and `Makefile`. Image paths are relative to that folder.

## 1. Introduction

DSD-8 is an 8-bit Harvard microprocessor written in Verilog. It has separate instruction and data memories, eight general-purpose registers, four condition flags, memory-mapped input/output ports, and an integrated UART for serial communication.
The project was not built only to make a processor that appears to work. Its checked-in proof is simulation: self-checking testbenches exercise the RTL and report failures when expected CPU, memory, I/O, or UART behaviour is missing. Retirement signals and waveforms make instruction-level behaviour visible. Broader golden-model and conformance results are historical project evidence; their scripts are not included in this repository snapshot.
### 1.1 Project Objectives

**The design objectives were to:**

- implement a complete 16-instruction, 16-bit-instruction processor in synthesizable-style Verilog;
- separate the processor into understandable modules with one responsibility each;
- prove the CPU first as a baseline, without depending on UART behaviour;
- add a UART as a memory-mapped peripheral using the existing IN and OUT instructions;
- verify the design using self-checking testbenches, retirement outputs, and EPWave timing diagrams; and
- document the design so another student can follow the flow from ISA to waveform.

### 1.2 Team and Module Ownership

| Member | Discipline | Semester | Modules Owned |
|---|---|:---:|---|
| **Israr Ali** | Computer Systems Engineering | 7th | `prog_counter`, `instr_memory`, `instr_decoder` |
| **Amir Qurban** | Computer Systems Engineering | 7th | `register_file`, `alu`, `flags_reg`; UART add-on integration; Yosys synthesis and FPGA/Quartus implementation work |
| **Usama bin Adam** | Electrical Engineering | 7th | `data_memory`, `control_unit`, `io_bus` |
<p align="center">
  <img src="./readme-all-pictures/readme-pictures/01-israr-ali.png" alt="Israr Ali" width="220">
  <img src="./readme-all-pictures/readme-pictures/02-amir-qurban.png" alt="Amir Qurban" width="220">
  <img src="./readme-all-pictures/readme-pictures/03-usama-bin-adam.png" alt="Usama bin Adam" width="220">
</p>
<div align="center">

**Figure 1: DSD-8 Project Team**

<em>Israr Ali, Amir Qurban, and Usama bin Adam.</em>

</div>

## 2. Development Process
The design was developed from the specification outward, rather than by writing one large Verilog file and debugging it at the end. Each stage produced evidence that could be checked before the next stage depended on it.
| Stage | Work completed | Evidence produced |
|---|---|---|
| **Specification** | ISA, module names, ports, and retirement interface fixed | Written design contract |
| **Architecture** | Datapath, memories, control FSM, and I/O map planned | Architecture diagram |
| **Modules** | PC, memories, decoder, registers, ALU, flags, control, and I/O bus implemented | Unit testbenches |
| **Baseline CPU** | Processor integrated without UART dependencies | Baseline programs and waveforms |
| **Verification** | Self-checking testbenches run against the RTL; retirement outputs and waveforms inspected | Testbench PASS/FAIL results and waveform evidence |
| **UART** | TX/RX FSMs, baud timing, status, and bus handshake added | UART and CPU-UART testbenches |
| **System proof** | Results, waveforms, lint, and documentation recorded | Final README and recorded logs |
The important design decision was to prove the baseline CPU first. If a UART test had failed before the CPU was trusted, the team would not have known whether the fault was in instruction execution, the I/O bus, or the serial hardware. The baseline removed that ambiguity.

## 3. Whole Project Architecture
DSD-8 is a multi-cycle Harvard processor. A 9-bit program counter addresses a 512-word instruction memory; each instruction is 16 bits. Data uses a separate 256-byte memory. The decoder extracts the opcode and operands, the control unit selects the operation, the register file supplies values, and the ALU and flags register produce arithmetic results and condition flags.

| Architecture part | Function |
|---|---|
| **Program** | `program.hex` contains 16-bit instruction words |
| **Fetch path** | Program counter -> instruction memory -> instruction decoder |
| **Control** | Control unit and multi-cycle FSM: FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, HALTED |
| **Datapath** | Register file R0-R7, ALU, and flags Z/N/C/V |
| **Data path** | 256-byte data memory for load and store instructions |
| **I/O path** | I/O bus with `io_ready` handshake for switches, buttons, LEDs, display, timer, and UART |
| **UART** | TX/RX serial pins using an 8N1 frame, baud counter, status flags, and bus handshake |
| **Verification** | Self-checking testbenches, retirement outputs, and waveforms; historical broader results are identified in Section 13 |

### 3.1 CPU-Only Baseline Architecture

The baseline is the processor core without an integrated UART. It contains the PC, instruction memory, decoder, control FSM, register file, ALU, flags, data memory, write-back selection, branch logic, and a generic I/O request/ready interface. This is the CPU-only reference used to verify instruction execution before adding a serial peripheral.

<div align="center">

**Figure 2A: DSD-8 CPU-Only Baseline Architecture**

<img src="./readme-all-pictures/readme-pictures/18-whole-project-architecture.svg" alt="CPU-only DSD-8 baseline architecture without UART" width="1000">

<em>The CPU baseline keeps the I/O interface generic: the connected device can be a testbench or another peripheral, and no UART logic is present.</em>

</div>

Read the baseline from left to right: the PC addresses instruction memory, the decoder and control FSM select the operation, and the register file supplies operands to the ALU. Results return through write-back; flags drive branch decisions that can change the PC. Loads and stores use the separate data memory. I/O stays generic: the CPU holds a request until the external device returns `io_ready`.

### 3.2 Complete CPU and UART Connectivity

The supplied complete-connectivity diagram extends the baseline with the UART and top-level routing. It is read alongside the baseline figure: the left-hand CPU path remains the processor, while the center routing block chooses between the UART and non-UART peripherals.

<div align="center">

**Figure 2B: Complete DSD-8 CPU and UART Connectivity**

<img src="./readme-all-pictures/readme-pictures/18-dsd8-complete-connectivity.png" alt="Complete DSD-8 CPU, UART, and peripheral connectivity diagram" width="1000">

<em>The figure shows CPU fetch/decode/datapath/writeback and branch paths, UART bus routing and serial TX/RX paths, reset/clock distribution, and the I/O ready handshake.</em>

</div>

### 3.3 Architecture Walkthrough

The integrated diagram is divided into the blue CPU region on the left, the orange UART region on the right, and the I/O/top-routing block between them. Its arrows show the main signal directions; the checklist along the bottom summarizes the connections.

**CPU instruction and datapath flow:** The 9-bit program counter (PC) selects a 16-bit word from instruction memory. The instruction register/decoder separates the opcode and register/address fields. The control unit and CPU FSM sequence the operation. The register file supplies operands to the ALU and provides values for memory or I/O operations. ALU results and condition flags (Z, N, C, V) feed writeback and branch logic. The write-back mux selects the value appropriate to the instruction (immediate, memory, I/O, or ALU result) for the destination register. Branch logic can load a new PC address; otherwise normal execution advances to the next instruction.

**CPU-to-peripheral routing:** The CPU presents an I/O port, read/write request, and write data to the I/O bus and top-level routing. Ports `F0` and `F1` select the UART; other ports use the external peripheral interface. The selected device's read data and `ready` signal are returned to the CPU. While a selected device is not ready, the CPU FSM holds the I/O instruction in its wait state and does not issue the next fetch.

**UART transmit and receive:** An `OUT` to data port `F0` queues a byte in the 16-entry TX FIFO. The TX state machine sends an 8-N-1 frame: start bit, eight data bits least-significant-bit first, then stop bit. On receive, the external `uart_rx` input passes through a two-flop synchronizer before the RX state machine samples the frame and queues the byte in the 16-entry RX FIFO. An `IN` from `F0` reads the oldest received byte. Status port `F1` reports TX space, RX data availability, and the sticky RX-overflow indication.

**Clock, baud, and reset:** The diagram's 50 MHz clock and 115200-baud settings give 434 system-clock cycles per serial bit (`50,000,000 / 115,200`, integer division). The shared reset initializes the CPU state and UART state/FIFOs. The bottom handshake summary captures the overall contract: request, wait for ready, complete the transfer, then return the CPU to fetch.

| Component | Responsibility |
|---|---|
| **Program counter** | Holds the address of the next 16-bit instruction |
| **Instruction memory** | Reads the selected word from the 512-word instruction memory |
| **Decoder** | Separates opcode, register fields, immediate value, address, condition, direction, and port |
| **Control unit** | Uses the FSM to select register, flag, memory, I/O, jump, branch, or halt behaviour |
| **Register file** | Supplies operands and receives the final writeback |
| **ALU and flags** | Calculates the result and updates Z, N, C, and V |
| **Data memory** | Handles load and store instructions |
| **I/O bus** | Connects IN and OUT instructions to peripherals through the `io_ready` handshake |
| **UART** | Converts a parallel CPU byte into a timed serial frame and received serial data into a byte |
| **Retirement** | Exposes PC, instruction, writes, and flags so a testbench can check completed instructions |
Most instructions take four clock cycles. LD takes five, while IN and OUT take four cycles plus any wait cycles needed by the selected peripheral. This is why io_ready is part of the architecture: a slow device can hold the CPU in the MEM/IO state without changing the instruction or losing its place.
### 3.4 Simulation Inside the Architecture
The checked-in simulation flow uses Icarus Verilog to compile the RTL with a self-checking testbench. The testbench loads a hex program from `tests/`, clocks the CPU, and checks retirement signals, final register values, memory effects, I/O handshakes, or UART bits as appropriate. For example, `tb_dsd8` prints one retirement record per instruction and fails immediately if an expected write or halt does not occur. Run the available suite with `make test` from the project root; the testbench list and outputs are in Section 12.

The golden-simulator and conformance-trace workflow described in some historical project results is not included in this repository snapshot. Those results are labelled as recorded rather than presented as a test command that can be run from this checkout.
### 3.5 Instruction Execution States

| State | Meaning |
|---|---|
| **FETCH** | The program counter selects an instruction from instruction memory |
| **DECODE** | The decoder extracts opcode, registers, immediate value, address, condition, direction, and port |
| **EXECUTE** | The control unit selects the operation and the ALU or control path produces its result |
| **MEM/IO** | Data memory or a peripheral is accessed; `io_ready` can hold the CPU here |
| **WRITEBACK** | Register, flag, or memory results are committed and recorded |
| **NEXT / HALTED** | The PC advances or branches, or the CPU enters HALTED after HLT |
The retirement output is asserted only after the architectural state has been updated. It is therefore evidence of a completed instruction, not merely evidence that the instruction was fetched.


### 3.6 Module-by-Module Reader's Guide
The design is divided into twelve RTL files. Each file has one main responsibility. This separation is deliberate: when a waveform is wrong, the team can ask which module owns the incorrect signal instead of searching through one large Verilog file.

The modules can be remembered in five groups:

```text
Address  -> prog_counter, instr_memory
Understand -> instr_decoder, control_unit
Work     -> register_file, alu, flags_reg, data_memory
Outside  -> io_bus, uart
Join     -> dsd8_cpu, dsd8_top
```

#### `prog_counter.v` — remembers where the program is
**Purpose:** The program counter, or PC, stores the 9-bit address of the instruction being fetched. It is the processor's bookmark in the instruction book.

**Main inputs:** `clk`, `reset`, `increment`, `load`, and `load_value`.
**Main output:** `value`, the current 9-bit PC.

**Clock and reset behaviour:** On a rising clock edge, reset has first priority and sets the PC to zero. If `load` is active, the PC jumps to `load_value`. Otherwise, if `increment` is active, it moves to the next instruction. If neither control is active, it holds its value, which is how the CPU can wait without losing its place.

**Connection:** Its output addresses `instr_memory`. The CPU decides when to increment or load it after jumps, branches, and completed instructions.

**One-line explanation:** `prog_counter` is a 9-bit register that either resets to zero, increments to the next instruction, or loads a jump/branch target.

#### `instr_memory.v` — the instruction book
**Purpose:** This module stores the program as 512 words of 16 bits. The Harvard architecture keeps these instructions separate from the 256-byte data memory.

**Main input:** `address`, normally supplied by the program counter.
**Main output:** `instruction`, the selected 16-bit instruction word.

**Clock and reset behaviour:** Reading is combinational: when the address changes, the selected instruction appears at the output. The memory contents are prepared in an `initial` block. All locations first become `0000` (`NOP`), and then `$readmemh` loads the selected hex program when an initialization file is provided.

**Connection:** The PC supplies the address and `instr_decoder` receives the instruction word.

**One-line explanation:** `instr_memory` is a 512×16-bit program store that returns the instruction selected by the PC.

#### `instr_decoder.v` — splits one instruction into named fields
**Purpose:** A 16-bit instruction is only a number until its fields are separated. The decoder gives names to the opcode and operand fields so the rest of the CPU does not repeatedly slice the same bits.

**Main input:** `instruction[15:0]`.
**Main outputs:** `opcode`, `rd`, `rs1`, `rs2`, `immediate`, `address`, `condition`, `direction`, and `port`.

The fields overlap because different instruction formats reuse the same bit positions. For example, bits `[7:0]` are an immediate value for `LDI`, but a port number for `IN` and `OUT`. The opcode tells the CPU which interpretation is correct.

**Clock and reset behaviour:** None. The decoder is combinational wiring; its outputs change whenever the instruction changes.

**Connection:** The opcode goes to `control_unit`; register fields go to `register_file`; immediate, address, condition, direction, and port fields are used by `dsd8_cpu`.

**One-line explanation:** `instr_decoder` translates a raw 16-bit word into the named fields required by the control and datapath.

#### `control_unit.v` — decides what kind of instruction this is
**Purpose:** The control unit examines only the opcode and produces permission signals. It does not calculate data and it does not store state.

**Main input:** `opcode`.
**Main outputs:** `writes_register`, `writes_flags`, `writes_memory`, `is_io`, `is_jump`, `is_branch`, and `is_halt`.

Examples make the rule clear:

- `LDI`, `LD`, and ALU instructions may write a register.
- ALU instructions and `CMP` may write flags.
- `CMP` writes flags only; it must not write a register.
- `ST` writes data memory.
- `IN` and `OUT` activate the I/O path.
- `HLT` requests the halted state.
**Clock and reset behaviour:** None. It is combinational opcode decoding with safe default values, so unused control outputs remain zero.

**Connection:** `dsd8_cpu` combines these permissions with its execution state and handshake signals before committing a result.

**One-line explanation:** `control_unit` converts an opcode into control permissions that tell the CPU what the instruction is allowed to change.

#### `register_file.v` — eight small working notebooks
**Purpose:** The register file stores R0–R7. Registers hold the values currently being used by instructions, such as an immediate byte, a loaded memory value, an ALU result, or a byte received from the UART.

**Main inputs:** Two read addresses, a write address, write data, `write_enable`, `clk`, and `reset`.
**Main outputs:** `read_data_a` and `read_data_b`.

**Clock and reset behaviour:** Both reads are combinational, so two operands can be supplied in the same cycle. Writing is synchronous: the selected register changes only on a rising clock edge when `write_enable` is active. Reset clears all eight registers to zero.

This timing matters in a waveform. Before the write edge, a read of the destination register still shows the old value. After the edge, it shows the new value.

**Connection:** Read data feeds the ALU, data-memory address/data paths, and I/O output. Write data is selected by `dsd8_cpu` from the immediate, ALU, memory, or I/O result.

**One-line explanation:** `register_file` provides two combinational reads and one clocked write for the eight general-purpose registers.

#### `alu.v` — the calculator
**Purpose:** The arithmetic logic unit performs ADD, SUB, AND, OR, XOR, SHL, SHR, and CMP. It also produces the condition information from which Z, N, C, and V are formed.

**Main inputs:** `opcode`, `operand_a`, and `operand_b`.
**Main outputs:** `result`, `zero`, `negative`, `carry`, and `overflow`.

**Clock and reset behaviour:** None. The ALU is combinational. When its opcode or operands change, the result and flag outputs settle to the new values without waiting for a clock edge. The separate `flags_reg` decides when those flag values become permanent architectural state.

Important details are:

- ADD uses a 9-bit intermediate result so carry-out is visible.
- SUB and CMP set carry to 1 when no unsigned borrow occurs.
- Logic operations clear carry and overflow.
- SHL moves the old bit 7 into carry.
- SHR is logical, so zero enters bit 7 and the old bit 0 enters carry.
**Connection:** Operands normally come from the register file. The result can return to the register file, while flag outputs go to `flags_reg`.

**One-line explanation:** `alu` is the combinational calculator for arithmetic, logic, shifts, comparison, and flag generation.

#### `flags_reg.v` — remembers the condition of the last result
**Purpose:** Flags allow a later branch instruction to make a decision based on an earlier arithmetic or compare instruction.

**Main inputs:** `clk`, `reset`, `write_enable`, and `flags_in`.
**Main output:** Stored `flags`, representing Z, N, C, and V.

**Clock and reset behaviour:** Reset clears all flags. On a rising edge with `write_enable`, the new flag values are stored. When `write_enable` is low, the old flags remain unchanged, even if the ALU output changes for another instruction.

**Connection:** The ALU produces candidate flags; the control unit decides whether the current opcode may update them; branch logic in `dsd8_cpu` reads the stored values.

**One-line explanation:** `flags_reg` is a 4-bit clocked register that preserves Z, N, C, and V until an instruction is allowed to replace them.

#### `data_memory.v` — the data cupboard
**Purpose:** Data memory stores 256 bytes that programs can load and store. It is separate from instruction memory, which is the defining feature of the Harvard organisation used here.

**Main inputs:** `clk`, `reset`, `address`, `write_enable`, and `write_data`.
**Main output:** `read_data`.

**Clock and reset behaviour:** Reading is combinational from the selected address. Writing occurs on a rising clock edge when `write_enable` is active. Reset clears all 256 bytes to zero.

The reset behaviour is useful for repeatable simulation because a load from an untouched location returns a known zero instead of an unknown `x`. In hardware, however, clearing every byte makes synthesis larger because the memory cannot always be mapped as a simple block RAM. The synthesis results later in this README show this cost clearly.

**Connection:** `LD` reads a byte into a register. `ST` writes a register value into memory. The address and data are selected by `dsd8_cpu` from decoded register fields.

**One-line explanation:** `data_memory` is a 256-byte store with combinational read, clocked write, and reset clearing.

#### `io_bus.v` — the doorway to peripherals
**Purpose:** The I/O bus carries a port number, write data, read data, read/write requests, and the ready handshake between the CPU and a peripheral.

**CPU-side signals:** `cpu_port`, `cpu_write_data`, `cpu_read_data`, `cpu_read`, `cpu_write`, and `cpu_ready`.
**Peripheral-side signals:** `peripheral_port`, `peripheral_write_data`, `peripheral_read_data`, `peripheral_read`, `peripheral_write`, and `peripheral_ready`.

**Clock and reset behaviour:** None in the bus itself. It forwards signals combinationally. The important behaviour is the ready contract: the CPU completes an I/O instruction only when the selected peripheral says the transfer is ready.

**Connection:** `dsd8_cpu` is on one side. The UART and other board/test peripherals are on the other side through `dsd8_top`.

**One-line explanation:** `io_bus` is the request-ready bridge that lets `IN` and `OUT` communicate with slow peripherals without losing data.

#### `uart.v` — serial translator and status peripheral
**Purpose:** The UART converts a parallel CPU byte into an 8-N-1 serial frame and reconstructs a received serial frame into a parallel byte. It exposes data port `F0` and status port `F1` to software.

**Main inputs:** System clock, reset, bus port/data/request signals, and serial `rx`.
**Main outputs:** Bus read data, `bus_ready`, and serial `tx`.

**Clock and reset behaviour:** Independent TX and RX finite-state machines run from the system clock. Reset returns TX to idle high, clears counters and shift registers, resets the 16-word TX and RX FIFOs, and clears the overflow flag. Baud counters hold each serial bit for `CLOCK_HZ / BAUD_RATE` cycles, which is 434 cycles at 50 MHz and 115200 baud.

**Connection:** The CPU reaches it through `IN` and `OUT`. It does not need a special UART instruction. Section 6 explains the hardware and Section 7 explains the Verilog blocks in detail.

**One-line explanation:** `uart` is a full-duplex, memory-mapped serial peripheral with independent transmit and receive FSMs plus ready/status handshaking.

#### `dsd8_cpu.v` — joins the processor modules and sequences execution
**Purpose:** This is the CPU integration module. It instantiates the PC, instruction memory, decoder, control unit, register file, ALU, flags register, data memory, and I/O interface, then sequences instruction execution.

**Main inputs:** `clk`, `reset`, I/O read data, and `io_ready`.
**Main outputs:** I/O port/data/request signals, `halted`, and retirement information used by testbenches.

The retirement outputs record the completed instruction, PC, register write, memory write, and flags. They are evidence for verification: a retirement pulse means an instruction has completed and its architectural effects can be checked.

**Clock and reset behaviour:** The CPU state register and architectural writes update on rising clock edges. Reset returns execution to the beginning and clears processor state through the connected modules. I/O instructions can wait for `io_ready`, so a slow peripheral does not force the CPU to abandon the instruction.

**Connection:** It is the processor core inside `dsd8_top`. It communicates with the UART and other peripherals only through the I/O signals.

**One-line explanation:** `dsd8_cpu` connects the datapath and control modules, executes instructions in sequence, waits correctly for I/O, and reports each retired instruction.

#### `dsd8_top.v` — joins CPU, UART, and external peripherals
**Purpose:** The top level is the complete system boundary used for integration and synthesis. It instantiates `dsd8_cpu` and `uart`, then routes each I/O access to either the UART or an external peripheral.

**Main inputs:** `clk`, `reset`, `uart_rx`, external peripheral read data, and external peripheral ready.
**Main outputs:** `uart_tx`, external peripheral port/data/request signals, and `halted`.

Ports `F0` and `F1` are selected for the UART. Other ports are forwarded to the external peripheral interface. Read data and ready are multiplexed back to the CPU from the selected destination.

**Clock and reset behaviour:** The top level contains routing logic rather than a separate execution FSM. Clock and reset are distributed to the CPU and UART.

**Connection:** This is the module a testbench or FPGA wrapper should instantiate when the complete CPU-plus-UART system is required. The CPU-only baseline uses `dsd8_cpu` instead.

**One-line explanation:** `dsd8_top` is the complete DSD-8 system top level that routes CPU I/O between the UART and external peripherals.

#### How one instruction passes through the modules
For `XOR R3, R1, R2`, the flow is:

1. `prog_counter` selects the instruction address.
2. `instr_memory` returns word `8650`.
3. `instr_decoder` extracts opcode `8`, destination R3, and sources R1 and R2.
4. `control_unit` permits a register write and flag update.
5. `register_file` supplies the values in R1 and R2.
6. `alu` calculates the XOR result and candidate flags.
7. On the committing clock edge, `register_file` stores the result in R3 and `flags_reg` stores the flags.
8. `dsd8_cpu` records the retirement and advances the PC.
For `OUT F0, R1`, the first steps are similar, but the value leaves through `io_bus` and `dsd8_top` routing to `uart`. The UART then sends the byte serially while its ready/status logic protects the transfer.

## 4. Instruction Set Architecture (ISA)
The ISA is explained before the timing diagrams because a waveform cannot be understood from signal names alone. The reader must first know how a 16-bit instruction word is divided into fields and what each opcode means.
### 4.1 Instruction Format
Bit 15 is on the left. In the table below, d = destination register, a = rs1, b = rs2, s = source register, i = 8-bit immediate, t = 9-bit address, c = branch condition, and p = I/O port.
| Opcode | Instruction | Bit Pattern | Flags Updated |
|:---:|---|---|---|
| `0` | **NOP** | `0000 000 0 00000000` | None |
| `1` | **LDI rd, imm** | `0001 ddd 0 iiiiiiii` | None |
| `2` | **LD rd, [rs1]** | `0010 ddd aaa 000000` | None |
| `3` | **ST [rs1], rs2** | `0011 sss aaa 000000` | None |
| `4` | **ADD rd, rs1, rs2** | `0100 ddd aaa bbb 000` | Z N C V |
| `5` | **SUB rd, rs1, rs2** | `0101 ddd aaa bbb 000` | Z N C V |
| `6` | **AND rd, rs1, rs2** | `0110 ddd aaa bbb 000` | Z N, C=V=0 |
| `7` | **OR rd, rs1, rs2** | `0111 ddd aaa bbb 000` | Z N, C=V=0 |
| `8` | **XOR rd, rs1, rs2** | `1000 ddd aaa bbb 000` | Z N, C=V=0 |
| `9` | **SHL rd, rs1** | `1001 ddd aaa 000 000` | Z N C, V=0 |
| `A` | **SHR rd, rs1** (logical) | `1010 ddd aaa 000 000` | Z N C, V=0 |
| `B` | **CMP rs1, rs2** (no register write) | `1011 000 aaa bbb 000` | Z N C V |
| `C` | **JMP addr** | `1100 000 ttttttttt` | None |
| `D` | **Bcc addr** | `1101 ccc ttttttttt` | None |
| `E` | **IN rd, port** | `1110 ddd 0 pppppppp` | None |
| `E` | **OUT port, rs** | `1110 sss 1 pppppppp` | None |
| `F` | **HLT** | `1111 000 0 00000000` | None |
The first hexadecimal digit is the opcode. For example, every instruction beginning with 1 is an LDI, every instruction beginning with 8 is an XOR, and every instruction beginning with E is an I/O instruction whose direction bit separates IN from OUT.
### 4.2 Flags and Branch Conditions
| Flag | Meaning |
|:---:|---|
| **Z** | Result is zero |
| **N** | Most-significant bit of the result is 1 |
| **C** | Carry-out for addition/shift; C=1 means no borrow for subtraction and compare |
| **V** | Signed overflow occurred |
Branch conditions are BEQ (Z=1), BNE (Z=0), BCS (C=1), BCC (C=0), BMI (N=1), BPL (N=0), BVS (V=1), and BVC (V=0).
After CMP a, b: equality gives Z=1; unsigned a >= b gives C=1; signed a < b is detected by N != V. CMP updates flags only and must not write a register.
### 4.3 Worked Instruction Decoding
The following examples are used later in the baseline and UART waveforms.
| Word | Binary Fields | Assembly Meaning | Result |
|:---:|---|---|---|
| `120D` | opcode 1, rd=001, immediate=00001101 | `LDI R1, 0D` | R1 becomes 0D |
| `1407` | opcode 1, rd=010, immediate=00000111 | `LDI R2, 07` | R2 becomes 07 |
| `8650` | opcode 8, rd=011, rs1=001, rs2=010 | `XOR R3, R1, R2` | R3 becomes 0D XOR 07 = 0A |
| `12A6` | opcode 1, rd=001, immediate=10100110 | `LDI R1, A6` | R1 becomes A6 |
| `E3F0` | opcode E, source=001, direction=1, port=F0 | `OUT F0, R1` | Byte A6 is written to UART data port |
| `E4F0` | opcode E, rd=010, direction=0, port=F0 | `IN R2, F0` | Received UART byte is copied into R2 |
| `E6F1` | opcode E, rd=011, direction=0, port=F1 | `IN R3, F1` | UART status byte is copied into R3 |
| `F000` | opcode F | `HLT` | CPU enters HALTED state |
### 4.4 I/O Port Map

| Port | Name | Direction | Meaning |
|:---:|---|:---:|---|
| `0x00` | **SWITCHES** | IN | 8 slide switches |
| `0x01` | **BUTTONS** | IN | 5 push buttons in bits 4:0 |
| `0x02` | **LEDS** | OUT | 8 LEDs |
| `0x10 / 0x11` | **SEG_VALUE / SEG_ENABLE** | OUT | Seven-segment value and digit enables |
| `0xF0` | **UART_DATA** | IN / OUT | OUT queues a byte; IN pops the oldest received byte |
| `0xF1` | **UART_STATUS** | IN | Bit 2: RX overflow; Bit 1: RX data available; Bit 0: TX FIFO space |
| `0x30 / 0x31` | **TIMER_COUNT / TIMER_CTRL** | IN / OUT | Free-running timer |
| `0x40` | **SLOW_ECHO** | IN / OUT | Test port that makes the CPU wait several cycles |
| Others | **UNMAPPED** | — | Reads return `0x00`; writes are ignored |
The UART therefore needs no special serial instruction. Software uses the same IN and OUT instructions as every other peripheral; only the port number changes.

## 5. Baseline CPU and First Timing Waveform
The baseline is the CPU-only reference version of DSD-8: the complete microprocessor, its memories, control FSM, datapath, and generic I/O handshake, without depending on the UART add-on for correctness. It is the known-good foundation against which later integration work and waveforms are judged.
### 5.1 Baseline Modules
| Baseline Part | Modules | Responsibility |
|---|---|---|
| **Instruction side** | `prog_counter`, `instr_memory`, `instr_decoder` | Select, fetch, and decode the next instruction |
| **Execution side** | `register_file`, `alu`, `flags_reg` | Store operands, calculate results, and record condition flags |
| **Memory and control** | `data_memory`, `control_unit`, `io_bus` | Access data/peripherals and sequence the instruction |
| **Top level** | `dsd8_cpu` | Connect the modules and produce retirement outputs |
In a baseline simulation, a program is loaded into instruction memory and the CPU fetches and executes it cycle by cycle. The testbench checks each retirement, expected register results, and the final halt, rather than checking only that the design compiles. The current baseline tests are self-checking; historical golden-trace comparisons are not runnable from this checkout.
### 5.2 First Timing Waveform: Multiply Loop Program

**Figure 3** shows the first 40 clock cycles of the `08_loop` multiply example. The program begins by loading the multiplier values and loop state into registers:

| Sequence / PC | Instruction or operation | Purpose / observed value |
|---|---|---|
| 0 | `LDI R1, 13` | Load multiplicand `0D` into R1 |
| 1 | `LDI R2, 7` | Load loop count `07` into R2 |
| 2 | `LDI R3, 0` | Initialise accumulated result to `00` |
| 3 | `LDI R4, 1` | Load loop decrement/control value |
| 4 | `LDI R5, 0` | Load comparison value |
| 5 | `CMP ...` | Set flags to test whether the loop continues |
| 6 | `BEQ/Bcc ...` | Branch according to the comparison flags |
| 7 | `ADD ...` | Add the multiplicand to the accumulator |
| 8 | `SUB ...` | Update the loop counter |

**Signal-by-signal reading:**

| Signal | What the waveform shows |
|---|---|
| `clk` | System clock; each vertical division is one cycle, and state changes align with clock edges |
| `rst_n` | Starts low, then rises; execution begins after reset is released |
| `current_state` | Moves through FETCH and the later execution states for each instruction |
| `pc` | Advances on instruction completion: `000 -> 001 -> 002 -> 003 -> 004 -> 005 -> 006 -> 007 -> 008` |
| `opcode` | LDI for the five initialisation instructions, followed by CMP, Bcc, ADD, and SUB |
| `rf_we` | Pulses for register writeback (LDI, ADD, SUB); CMP and branch do not write registers |
| `alu_result` | Progresses `00 -> 07 -> 00 -> 0D -> 06` in the displayed sequence |
| `r1` | Changes from `00` to `0D`, confirming the first LDI |
| `r2` | Changes from `00` to `07`, confirming the second LDI |
| `r3` | Remains `00` through initialisation and comparison, then becomes `0D` after the first ADD |

A register changes at writeback, not when its instruction is fetched. The `rf_we` pulse, PC advance, and new register value therefore belong to the same completed instruction.
<div align="center">

**Figure 3: Baseline CPU Multiply-Loop Timing**

<img src="./readme-all-pictures/readme-pictures/05-cpu-waveform.png" alt="Baseline CPU multiply-loop timing waveform" width="900">

<em>The PC advances from <code>000</code> to <code>008</code>; LDI instructions initialise R1=0D, R2=07, and R3=00; CMP and Bcc control the loop; ADD changes the accumulator to 0D; and SUB reduces the loop value to 06. Register values change only when <code>rf_we</code> pulses at writeback.</em>

</div>
### 5.3 Clock-Level Interpretation of a Baseline Instruction
Figure 5A separates the waveform into the four logical phases that a reader should identify. It does not add extra hardware states; it explains how the existing FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, and NEXT/HALT states are grouped around the rising edges.

<div align="center">

**Figure 5A: Baseline Instruction Execution at Clock Level**

<img src="./readme-all-pictures/readme-pictures/22-baseline-clock-level.svg" alt="Clock-level baseline CPU instruction execution" width="900">

<em>The diagram follows word 8650 through fetch, decode, ALU execution, writeback, and retirement.</em>

</div>

For `8650`, the process can be read edge by edge:

| Clock interval | PC / state | Actual event | Observable evidence |
|---|---|---|---|
| Before edge A | PC = 2 | `instr_memory` addresses word 2 | `retire_ir` still shows the previous completed instruction |
| Edge A | FETCH -> DECODE | Instruction word `8650` becomes valid | Decoder produces opcode `8`, destination R3, sources R1 and R2 |
| Edge B | DECODE -> EXECUTE | Register file presents R1 and R2 | R1=`0D`, R2=`07` can be held stable while ALU inputs settle |
| Between edges | EXECUTE | The combinational ALU calculates `0D XOR 07` | ALU result becomes `0A`; candidate flags settle |
| Edge C | EXECUTE -> WRITEBACK | Architectural register write occurs | R3 becomes `0A` and `rf_we` pulses |
| Edge D | WRITEBACK -> NEXT | Instruction is retired | `retire_ir=8650`, `retire_rf_data=0A`, PC advances |

This ordering matters in a viva because it prevents two common misunderstandings. First, the ALU output is combinational and may change while the instruction is still in EXECUTE. Second, it is the writeback edge—not the edge that merely fetches the word—that makes R3 become `0A`. Retirement is therefore evidence that the architectural effect has happened, while the instruction word alone does not prove that the effect is complete.

The I/O path follows the same principle but inserts waiting in MEM/IO. For `OUT F0, R1`, a rising edge does not retire the instruction merely because the command is issued. The CPU keeps the operation active until `io_ready` indicates that the selected UART or external peripheral has accepted it. A low-ready interval is therefore an intentional architectural wait, not an unknown or lost transfer.
### 5.4 Baseline Smoke Program and EPWave Proof
The smaller baseline smoke program is used because every instruction and every result can be checked directly:

| PC | Instruction | Assembly | Architectural Result | What It Proves |
|:---:|:---:|---|---|---|
| `0` | `120D` | `LDI R1, 0D` | R1 = 0D | Fetch, decode, and immediate writeback |
| `1` | `1407` | `LDI R2, 07` | R2 = 07 | Second register write and PC advance |
| `2` | `8650` | `XOR R3, R1, R2` | R3 = 0A | Register reads, ALU operation, and flags |
| `3` | `F000` | `HLT` | halted = 1 | Clean stop after four retired instructions |

In **Figure 4**, read the retirement signals from left to right:

| Order | `retire_ir` | Register write / result | What it proves |
|---:|---|---|---|
| 1 | `120D` | `retire_rf_addr` selects R1; `retire_rf_data` is `0D` | Immediate load and register writeback |
| 2 | `1407` | R2 receives `07` | Second register write and PC advance |
| 3 | `8650` | R3 receives `0A` (`0D XOR 07`) | Register reads, XOR result, and flags |
| 4 | `F000` | Retired count reaches 4; `halted` rises | Clean halt after all four instructions |

The memory and I/O retirement signals remain quiet because this program contains no load, store, IN, or OUT instruction. That absence is also useful evidence: the control unit is not generating false memory or I/O writes during register-only instructions.
<div align="center">

**Figure 4: Baseline `tb_dsd8` EPWave Smoke-Test Timing**

<img src="./readme-all-pictures/readme-pictures/06-baseline-tb-dsd8-epwave-waveform.png" alt="Baseline tb_dsd8 EPWave smoke-test waveform" width="900">

<em>Instructions <code>120D</code>, <code>1407</code>, <code>8650</code>, and <code>F000</code> retire in order at PC 0-3, producing R1=0D, R2=07, R3=0A, four retired instructions, and <code>halted=1</code>.</em>

</div>
### 5.5 I/O Wait Timing
Before the UART is introduced, Figure 5 explains the general I/O wait mechanism that the UART later uses. The CPU accesses slow test port 0x40. While io_ready is low, the CPU remains in MEM/IO and the instruction does not retire. On the first clock edge where io_ready is high, the transfer completes and execution continues.
<div align="center">

**Figure 5: I/O-Ready Handshake Timing**

<img src="./readme-all-pictures/readme-pictures/04-i-o-handshake.png" alt="I/O-ready handshake timing" width="900">

<em>A low <code>io_ready</code> holds the CPU in MEM/IO; the instruction completes only after the peripheral raises <code>io_ready</code>.</em>

</div>
The recorded multiply example computes 13 × 7, retires 51 instructions in 212 cycles, and leaves 0x5B (91) on the LEDs. That example exercises repeated control flow and arithmetic, not just one isolated ALU operation.

## 6. UART Hardware Design
### 6.1 Purpose and Design Requirements

A **UART** (Universal Asynchronous Receiver/Transmitter) converts between the CPU's parallel 8-bit data and a one-wire serial stream. **Asynchronous** means that no separate clock wire is sent with the data. Both sides must therefore agree in advance on the baud rate and frame format, and the receiver must recover bit timing from the start bit.

| Requirement | DSD-8 Implementation |
|---|---|
| **CPU interface** | Memory-mapped ports `F0` for data and `F1` for status |
| **Frame format** | **8N1:** 1 start bit, 8 data bits, no parity, 1 stop bit |
| **Bit order** | Least-significant bit first |
| **Default clock** | 50 MHz |
| **Default baud rate** | 115200 baud |
| **Transmit storage** | A 16-byte TX FIFO plus an 8-bit shift register |
| **Receive storage** | A 16-byte RX FIFO plus an 8-bit assembled-frame register |
| **CPU synchronisation** | `bus_ready` handshake; CPU waits when the RX FIFO is empty or the TX FIFO is full |
| **Reset state** | TX line idle high, both FSMs idle, counters/FIFO pointers cleared, overflow flag cleared |

### 6.1.1 Industrial UART Context
Before discussing this implementation, it is useful to understand what a UART normally represents in a processor system. The basic bit-format and baud rules are old and simple, but a production peripheral must also decide how the CPU is kept from losing data under software delay. In an industrial or commercial interface, the UART is therefore usually part of a complete device-register and buffering system rather than just two small state machines.

<div align="center">

**Figure 5B: Industrial UART Concept and DSD-8 Scope**

<img src="./readme-all-pictures/readme-pictures/23-industrial-uart.svg" alt="Industrial UART concept compared with DSD-8" width="900">

<em>A general UART provides baud generation, line-format control, FIFOs, status/error logic, and CPU notification; DSD-8 keeps the essential serial datapath but reduces the surrounding interface.</em>

</div>

A typical commercial UART contains a programmable divisor or baud generator, TX and RX FIFOs, an interrupt controller, error reporting, and a register interface for format selection and diagnostics. The 16550, for example, separates CPU-visible registers from internal shift registers and buffers. It can tolerate substantial software delay because bytes enter a FIFO rather than being held only by the transmitter or receiver state. It can also report parity, framing, overrun, and line-break conditions and use interrupts to notify the CPU.

DSD-8 adopts the essential 8N1 protocol but makes several conscious scope decisions:

| Design decision | DSD-8 treatment | Engineering consequence |
|---|---|---|
| Baud timing | Parameterized by `CLOCK_HZ / BAUD_RATE`, but fixed for a compiled configuration | No runtime divisor registers |
| Frame format | Fixed 8 data bits, no parity, one stop bit | Simple, predictable FSM |
| TX buffering | 16-byte TX FIFO | CPU may queue several bytes before transmission |
| RX buffering | 16-byte RX FIFO | Serial input can survive short CPU delays |
| CPU notification | Polling through F1 plus bus-ready waiting | No interrupt latency or interrupt priority hardware |
| Error reporting | RX FIFO overflow flag only | Framing/parity details are not stored |
| Flow control | None | The CPU and external link must tolerate the FIFO and software timing |

### 6.2 Hardware Block Diagram
Figure 6 shows the connected path through every UART block. For transmit, follow `OUT F0` from the CPU through top-level port routing and the UART bus interface, then through the TX FIFO and TX FSM to `uart_tx`. Receive travels the other way: `uart_rx` passes through the synchronizer and RX FSM into the RX FIFO, then the bus interface returns the byte to the CPU on `IN F0`. The status/ready block reads both FIFO states and returns F1 status and handshake information to the bus.
<div align="center">

**Figure 6: DSD-8 UART Hardware Architecture**

<img src="./readme-all-pictures/readme-pictures/19-uart-architecture.svg" alt="Connected DSD-8 UART architecture showing CPU bus, TX FIFO and FSM, serial pins, RX synchronizer and FSM, RX FIFO, and status-ready feedback" width="1100">

<em>Each arrow terminates at the block that consumes or produces that signal. TX is an 8-N-1 frame, RX is synchronized before sampling, and F1/bus_ready feedback is connected to TX/RX FIFO status.</em>

</div>

#### UART Serial Transmission: TX to RX

This figure shows a DSD-8 UART transmit frame and how a receiving UART sees it. The CPU supplies a parallel byte; the transmitter serializes it on `uart_tx`, which connects to the receiver's `uart_rx`. The labeled intervals show the idle-high line, low start bit, data bits D0-D7, and high stop bit. Red dashed markers indicate bit boundaries, and the receiver samples the data using the same baud rate.

**Figure 6B: DSD-8 UART Transmission Frame and Timing**

<img src="./readme-all-pictures/readme-pictures/34-uart-serial-transmission.png" alt="DSD-8 UART A6 transmit frame showing idle high, a low start bit, D0-D7 sent least-significant bit first, a high stop bit, 50 MHz clock, 115200 baud timing, FIFO and status behavior, and the TX-to-RX signal path" width="1100">

<em>For byte A6 (binary 1010 0110), the wire sends D0 first, giving the data-bit order 0, 1, 1, 0, 0, 1, 0, 1. Including the start and stop bits, the 8-N-1 frame takes 10 bit periods: at 115200 baud with a 50 MHz clock, that is 434 clocks per bit and about 86.8 microseconds per frame. The lower panel summarizes reset state, TX/RX FIFO paths, F1 status bits, and features this educational UART does not implement.</em>

**Main hardware blocks:**

| Block | Hardware Function |
|---|---|
| **Port decoder** | Recognises `bus_port == F0` and `bus_port == F1` |
| **Bus-ready logic** | Tells the CPU whether an IN or OUT operation can complete now |
| **Read multiplexer** | Returns received data for F0, status for F1, and zero otherwise |
| **TX FSM** | Sequences IDLE -> START -> DATA -> STOP |
| **TX shift register** | Holds the byte and presents one bit at a time, LSB first |
| **TX baud counter** | Holds every transmitted bit for `CLKS_PER_BIT` clock cycles |
| **RX synchroniser** | Passes asynchronous RX through `rx_meta` and `rx_sync` flip-flops |
| **RX FSM** | Detects the start bit, samples eight data bits, and checks the stop bit |
| **RX shift register** | Rebuilds the received byte from serial bits |
| **RX FIFO** | Stores up to 16 complete received bytes and an overflow status |
| **Status logic** | Produces `{5'b00000, rx_overflow, rx_fifo_count != 0, tx_fifo_count < 16}` |
### 6.3 Baud-Rate Timing Calculation
The number of system-clock cycles in one serial bit is:

```text
CLKS_PER_BIT = CLOCK_HZ / BAUD_RATE
             = 50,000,000 / 115,200
             = 434 clock cycles (integer division)
```

**Timing summary:**

- One bit lasts **434 clock cycles**.
- One complete 10-bit frame lasts **4,340 clock cycles**.
- At 50 MHz, one frame lasts approximately **86.8 microseconds**.
- The actual baud rate is approximately **115,207 baud**, close to the nominal **115200 baud**.
In accelerated testbenches, a smaller CLKS_PER_BIT value may be used so that simulation finishes quickly. That changes simulation time, not the UART protocol: the order of start, data, and stop bits remains the same.

<div align="center">

**Figure 6A: Baud Calculations and TX/RX Demonstration**

<img src="./readme-all-pictures/readme-pictures/24-uart-tx-rx-demos.svg" alt="UART baud calculations, TX A6, and RX 3C demonstrations" width="900">

<em>The figure contrasts the real default setting with the accelerated test setting and explains the bit order of A6 and the receive result 3C.</em>

</div>
### 6.4 Transmitter Hardware

The transmitter is controlled by `tx_state`, `tx_count`, `tx_bit`, and `tx_shift`.

| TX State | TX Line | Hardware Action | Next State |
|---|:---:|---|---|
| **TX_IDLE** | 1 | Wait until TX FIFO count is nonzero; pop the oldest byte into `tx_shift` | TX_START |
| **TX_START** | 0 | Hold the start bit for one bit period | TX_DATA |
| **TX_DATA** | Current data bit | Output `tx_shift[0]`, shift right, and repeat for 8 bits | TX_STOP after bit 7 |
| **TX_STOP** | 1 | Hold the stop bit for one bit period | TX_IDLE |
The byte is shifted right because UART sends the least-significant bit first. After tx_shift[0] has been placed on the TX line, {1'b0, tx_shift[7:1]} moves the next data bit into position 0.
The TX FIFO accepts a CPU byte whenever a slot remains, even while another byte is being transmitted. The CPU waits only when all 16 slots are occupied. This separates bus traffic from serial timing: software can queue several bytes, while the TX FSM removes and transmits the oldest one when it reaches TX_IDLE.
### 6.5 Receiver Hardware

The receiver is controlled by `rx_state`, `rx_timer`, `rx_bit`, `rx_shift`, and the 16-byte `rx_fifo`. Because external RX is asynchronous to the CPU clock, it first passes through synchroniser flip-flops `rx_meta` and `rx_sync`. This reduces metastability risk when the serial line changes near a clock edge.

| RX State | Hardware Action | Next State |
|---|---|---|
| **RX_IDLE** | Wait for synchronised RX to fall from idle 1 to start bit 0 | RX_START |
| **RX_START** | Wait approximately half a bit period and confirm RX is still 0 | RX_DATA if valid; otherwise RX_IDLE |
| **RX_DATA** | Sample one bit every full bit period and shift it into `rx_shift` | RX_STOP after bit 7 |
| **RX_STOP** | Wait one bit period and check that RX has returned to 1 | RX_IDLE |
Sampling near the centre of each bit is important. Sampling at the edge would be sensitive to small timing differences between transmitter and receiver. The half-bit delay in RX_START aligns the following samples with the centres of the data bits. The two-cycle synchroniser latency is subtracted from that delay.
Received bits are inserted with:
rx_shift <= {rx_sync, rx_shift[7:1]};
The first received bit is D0. It is shifted right seven more times as D1–D7 arrive, so after eight samples D0 is in bit position 0 and D7 is in bit position 7. The reconstructed byte is therefore in normal parallel order.
When a valid stop bit is seen, `rx_shift` is written to the RX FIFO if space remains. Reading port F0 removes the FIFO head and returns that byte. The RX-available status bit is set when `rx_fifo_count != 0`. If a frame completes while the FIFO is full and no read occurs during the same edge, `rx_overflow` is set. The FIFO is intentionally deeper than the original receive-byte register, but software must still drain it when a sustained serial stream arrives.
### 6.6 Status and Bus Handshake
**Status port F1:**

| Bit 7:3 | Bit 2 | Bit 1 | Bit 0 |
|:---:|:---:|:---:|:---:|
| Always 0 | **RX_OVERFLOW** | **RX_DATA** | **TX_FIFO_SPACE** |

- `TX_FIFO_SPACE=1`: at least one TX-FIFO slot is available.
- `RX_DATA=1`: at least one received byte is waiting in the RX FIFO.
- `RX_OVERFLOW=1`: a completed frame was received while the RX FIFO was full.
> **Status examples:**
>
> - After reset: `01` means TX FIFO space is available and the RX FIFO is empty.
> - After receive: `03` means RX data is available and TX FIFO space is available.
> - After receiving a full FIFO with no simultaneous read: `07` means overflow plus RX data plus TX FIFO space.
> - After drain: status `05` can remain if overflow is latched until reset.
The `bus_ready` signal completes the hardware/software contract:

| CPU Operation | Ready Condition | Reason |
|---|---|---|
| **Read F0** | `rx_fifo_count != 0` | Wait until at least one complete byte exists |
| **Write F0** | `tx_fifo_count < 16` | Reject a write only while the TX FIFO is full |
| **Read F1** | Always ready | Status can be inspected at any time |
| **Write F1** | Always ready, but no state changes | F1 status is read-only |
| **Access another port** | Ready from the UART point of view | Another peripheral owns that port |
This handshake is why an IN instruction can appear to take a long time in a waveform. The CPU is not stuck; it is correctly waiting for serial bits to arrive.
### 6.7 Reset and Limitations
On a rising clock edge with reset=1, the transmitter returns to TX_IDLE, the TX pin returns to idle 1, the receiver returns to RX_IDLE, counters and pointers clear, and the RX-overflow flag clears.
The present UART remains small and explainable but is more robust than a one-byte register. It has fixed 8N1 format, parameter-selected baud timing, separate 16-byte TX/RX FIFOs, no parity generation/checking, no interrupt output, no RTS/CTS flow control, and no separate framing or parity error register. A bad stop bit is not pushed to the RX FIFO.

### 6.8 Hex Program Files: Which File Is Used, When, and Why

A hex file is the program stored in instruction memory. Each line is one 16-bit instruction written in hexadecimal. The CPU does not execute the file directly; `instr_memory` loads the words, the PC selects one word at a time, and the decoder interprets its fields. This subsection connects the UART hardware just described to the CPU and UART test programs used later in Section 9. The files are in `tests/`, and the Makefile runs the testbenches from the project root.

Three program files provide progressively broader checks:

| Hex file | Main testbench | What it proves | Why this program exists |
|---|---|---|---|
| `tests/program.hex` | `tb_dsd8` | Fetch, decode, immediate loads, XOR, retirement, and halt | Smallest complete CPU smoke test |
| `tests/features.hex` | `tb_cpu_features` | Data-memory store/load, compare flags, branch, I/O wait, `IN`, `OUT`, and halt | Exercises CPU features not reached by the smoke test |
| `tests/uart_cpu.hex` | `tb_uart_cpu` | CPU transmits through UART, waits for a received byte, reads status, and halts | Proves complete CPU-UART integration |

#### `program.hex` - baseline smoke program

```text
120D
1407
8650
F000
```

**Meaning:**

1. `120D` loads `0D` into R1.
2. `1407` loads `07` into R2.
3. `8650` calculates `R3 = R1 XOR R2 = 0A`.
4. `F000` halts the CPU.

This file is used first because every result can be checked by hand. If this program fails, the problem is in the basic CPU path, not in the UART.

#### `features.hex` - CPU feature program

```text
1220
14AB
3440
2640
B0D0
D408
19EE
C009
EA40
E541
F000
```

This program goes further than the smoke test. It loads values, stores and reloads data through data memory, compares values, takes a conditional branch, performs input and output through test ports, and halts. Its purpose is to prove that the CPU is not merely able to execute four simple instructions; it can also use memory, flags, control flow, and the I/O handshake.

The same words in `tests/features.hex` are also loaded by `tb_modules` when checking that instruction memory returns the expected instruction at each address. That does not mean `tb_modules` executes the whole program as a CPU test; it checks the memory block itself.

#### `uart_cpu.hex` - CPU-UART integration program

```text
12A6
E3F0
E4F0
E6F1
F000
```

**Meaning:**

1. `12A6` loads transmit byte `A6` into R1.
2. `E3F0` writes R1 to UART data port `F0`.
3. `E4F0` waits for a received byte and reads it into R2.
4. `E6F1` reads UART status into R3.
5. `F000` halts the CPU.

In the recorded test, the testbench sends `3C` into the UART receiver. The expected final state is `R1=A6`, `R2=3C`, and `R3=01`. This program is used only after the baseline CPU and standalone UART have been checked, because it tests the complete path:

```text
CPU instruction -> I/O bus -> UART TX/RX -> status -> CPU register
```

#### How the hex file reaches instruction memory

The loading chain is:

```text
testbench parameter
    -> dsd8_cpu IMEM_FILE
    -> instr_memory INIT_FILE
    -> $readmemh(INIT_FILE, memory)
```

In this repository, run simulations from the project root: the testbenches pass paths such as `tests/program.hex` to the `IMEM_FILE` parameter, and those paths are resolved relative to the simulator's working directory. Running from another directory can make `$readmemh` fail; the instruction-memory initialization then leaves unspecified program locations as `0000`, which can look like repeated `NOP` instructions.

For EDA Playground, upload the required hex file with the design files or embed its words in the instruction-memory initialization. The instruction sequence and expected results stay the same; only the file-loading setup changes.

#### Which file should a new reader run first?

Run them in this order:

1. `program.hex` with `tb_dsd8` to trust the baseline CPU.
2. `features.hex` with `tb_cpu_features` to trust memory, branch, and I/O behaviour.
3. `tb_uart_axi_lite` without a CPU hex program to check the UART through its AXI4-Lite wrapper.
4. `uart_cpu.hex` with `tb_uart_cpu` to trust the complete system.

This order follows the development method of the project: prove the small part first, then add one layer at a time. When a later test fails, the earlier PASS results narrow down where the fault can be.

### 6.9 Understanding the UART: A Reader's Guide

This section explains the UART in simple words before the Verilog code is discussed. Its purpose is that a new reader should understand not only *what* the UART does, but also *why* each part exists and *how* one byte travels through the complete system.

#### 6.9.1 What problem does the UART solve?

The CPU works with complete bytes. For example, the CPU can place the byte `A6` on an 8-bit data bus in one operation. An external serial device, however, does not receive eight bits at the same time. It receives one bit at a time on a single wire.

The UART is the translator between these two worlds:

- On the CPU side, data is **parallel**: one complete byte.
- On the external side, data is **serial**: one bit at a time.
- For transmission, the UART converts a parallel byte into serial bits.
- For reception, the UART collects serial bits and converts them back into a parallel byte.

A simple analogy is a person sending a word letter by letter. The CPU gives the complete word to the UART, and the UART speaks it one letter at a time. When a reply arrives letter by letter, the UART collects the letters and gives the complete word back to the CPU.

#### 6.9.2 Why is it called asynchronous?

UART means **Universal Asynchronous Receiver/Transmitter**.

It is asynchronous because the transmitter and receiver do not share a serial clock wire. Both sides agree in advance on the speed, called the **baud rate**. In this project, the baud rate is 115200 bits per second.

The receiver detects the beginning of a frame from the start bit. After that, it samples each following bit at the agreed time. Correct baud timing is therefore essential. If the transmitter and receiver use very different baud rates, the receiver samples at the wrong moments and reconstructs the wrong byte.

#### 6.9.3 The 8-N-1 frame

This project uses the common **8-N-1** format:

- **8** data bits
- **N** means no parity bit
- **1** stop bit

One complete frame contains:

| Part | Value | Purpose |
|---|---:|---|
| Idle | 1 | The line remains high when nothing is being sent |
| Start bit | 0 | Tells the receiver that a new frame is beginning |
| Data bits | 8 bits | The actual byte, sent least-significant bit first |
| Stop bit | 1 | Marks the end of the frame and returns the line to idle |

Sending one byte therefore requires 10 serial bit periods: one start bit, eight data bits, and one stop bit.

#### 6.9.4 Example: sending byte A6

The byte `A6` in binary is:

```text
10100110
```

UART sends the least-significant bit first, so the data bits appear on the wire in this order:

```text
0, 1, 1, 0, 0, 1, 0, 1
```

Including the start and stop bits, the complete frame is:

```text
Idle | Start | D0 D1 D2 D3 D4 D5 D6 D7 | Stop | Idle
  1  |   0   |  0  1  1  0  0  1  0  1 |   1  |  1
```

This LSB-first order sometimes confuses new readers. The byte has not been reversed or damaged. The receiver places the first received data bit into bit position 0, the second into bit position 1, and so on. After eight data bits, the original byte `A6` is reconstructed.

#### 6.9.5 Baud-rate timing in this project

The system clock is 50 MHz, so one clock period is 20 ns.

At 115200 baud, one serial bit lasts approximately:

```text
1 / 115200 = 8.68 microseconds
```

The number of system clocks in one bit period is approximately:

```text
50,000,000 / 115,200 = 434 clocks
```

The UART therefore holds each transmitted bit for about 434 system-clock cycles. Because one frame contains 10 bits, one complete byte takes approximately:

```text
10 x 434 = 4340 system clocks
10 x 8.68 us = 86.8 us
```

This explains why UART communication looks very slow beside CPU instructions. The CPU can execute an instruction in a few clock cycles, but a serial byte needs thousands of clock cycles to cross the wire.

#### 6.9.6 How transmission works

Transmission follows these steps:

1. The CPU executes an `OUT` instruction to port `F0`.
2. The I/O bus presents the byte and a write request to the UART.
3. If the transmitter is free, the UART accepts the byte.
4. The transmit state machine sends the start bit `0`.
5. It sends the eight data bits, LSB first.
6. It sends the stop bit `1`.
7. The transmit line returns to idle `1`.
8. The transmitter becomes ready for another byte.

The transmit state machine is:

```text
IDLE -> START -> DATA -> STOP -> IDLE
```

The shift register is important during the DATA state. It holds the byte and presents one bit at a time to the `tx` pin. After each bit period, the next bit is selected.

#### 6.9.7 How reception works

Reception is the reverse process:

1. The receiver waits while `rx` is idle high.
2. A falling edge from `1` to `0` indicates a possible start bit.
3. The receiver waits until approximately the middle of the start-bit period and checks that the line is still low.
4. It samples each data bit near the middle of its bit period.
5. The sampled bits are placed into the receive shift register.
6. After eight data bits, the receiver checks the stop bit.
7. If the stop bit is valid and RX FIFO space remains, the completed byte is stored in the receive FIFO.
8. The RX-DATA status bit becomes 1, informing the CPU that at least one byte is ready.

Sampling near the middle of each bit is safer than sampling near an edge. Near an edge, a small timing difference can cause the receiver to read the previous or next bit. The middle of the bit gives the greatest timing margin.

Because the external `rx` signal is asynchronous to the system clock, it first passes through two synchroniser flip-flops. This reduces the risk of metastability when the serial line changes close to a clock edge.

#### 6.9.8 CPU-visible ports

The CPU does not directly control the serial pins. It communicates with the UART through I/O ports:

| Port | CPU operation | Meaning |
|---|---|---|
| `F0` | `OUT` | Send a byte through the transmitter |
| `F0` | `IN` | Read the most recently received byte |
| `F1` | `IN` | Read UART status |

Port `F0` is shared because the direction of the instruction decides the operation. Writing to `F0` means transmit. Reading from `F0` means receive.

#### 6.9.9 Status register

The status value read from port `F1` contains:

| Bit | Name | Meaning when 1 |
|---:|---|---|
| 0 | TX ready | The transmitter can accept a byte |
| 1 | RX valid | A received byte is waiting to be read |

Examples:

| Status | Meaning |
|---:|---|
| `00` | Transmitter busy and no received byte is waiting |
| `01` | Transmitter ready, no received byte is waiting |
| `02` | Transmitter busy, received byte is waiting |
| `03` | Transmitter ready and received byte is waiting |

Reading the received byte from `F0` clears the RX-valid indication. This tells the UART that the CPU has taken the byte and that the receive register can be used again.

#### 6.9.10 Handshaking between CPU and UART

Handshaking means that the CPU and UART agree on when a transfer is complete. The CPU must not assume that a byte has been accepted merely because it issued an instruction.

For transmission:

- The CPU requests a write to port `F0`.
- The UART indicates whether the transmitter is ready.
- The transfer completes only when the UART accepts the byte.

For reception:

- The CPU requests a read from port `F0`.
- If no byte has arrived, the transfer cannot complete yet.
- When a complete valid frame arrives, the byte is pushed into the RX FIFO.
- The CPU receives the oldest byte and the RX-DATA indication clears when the FIFO becomes empty.

During the integrated CPU test, the CPU waits in its I/O state until the UART side is ready. This waiting is correct behaviour, not a stuck processor. Serial communication is much slower than the CPU clock, so waiting is expected.

#### 6.9.11 Example CPU program

The UART integration program is:

```text
12A6    LDI R1, A6      ; Place byte A6 in register R1
E3F0    OUT R1, F0      ; Send A6 through the UART
E4F0    IN  R2, F0      ; Wait for and read a received byte
E6F1    IN  R3, F1      ; Read UART status
F000    HLT             ; Stop the processor
```

In the testbench, the external serial input sends byte `3C`. The expected final result is:

```text
R1 = A6    Byte selected for transmission
R2 = 3C    Byte received from the serial input
R3 = 01    Transmitter ready and no unread received byte
```

The status becomes `01` because the received byte has already been read from `F0`, clearing RX valid, while the transmitter is ready again.

#### 6.9.12 Why TX and RX are independent

The transmitter and receiver have separate state machines and separate serial pins:

- `tx` carries data from DSD-8 to the external device.
- `rx` carries data from the external device to DSD-8.

Because these paths are independent, transmission and reception can happen at the same time. This is called **full-duplex** communication.

For two devices to communicate, the connections are crossed:

```text
DSD-8 TX  ->  External device RX
DSD-8 RX  <-  External device TX
DSD-8 GND --  External device GND
```

The common ground is necessary because both devices must agree on the voltage reference for logic 0 and logic 1.

#### 6.9.13 Common misunderstandings

**The CPU is not sending eight wires to the outside world.**  
The CPU gives one parallel byte to the UART. Only the UART serial pin carries the bits one by one.

**The start bit is not part of the data.**  
It only announces that a frame is beginning.

**The stop bit is not part of the data.**  
It marks the end of the frame and gives the receiver time before the next frame.

**A long wait during IN is not automatically a bug.**  
The CPU may simply be waiting for the external device to finish sending a complete serial frame.

**Status and data are different things.**  
Port `F0` carries the byte. Port `F1` tells the CPU whether the transmitter is ready and whether a received byte is waiting.

**LSB-first does not mean the byte is reversed.**  
The receiver stores the first arriving bit as bit 0 and the last arriving data bit as bit 7, reconstructing the original byte.

#### 6.9.14 Limitations of this educational UART

This UART is intentionally small and explainable. Its main limitations are:

- Fixed 115200 baud rate
- Fixed 8-N-1 frame format
- No parity generation or checking
- No interrupt output
- No RTS/CTS hardware flow control
- No separate framing-error status bit
- FIFO depth is fixed at 16 words; there is no threshold or DMA interface

The fixed 16-byte RX FIFO is more tolerant than a one-byte register, but it is still much smaller than production buffers and has no interrupt threshold. Sustained data faster than software can drain it will set the overflow flag. A commercial UART normally adds programmable thresholds, interrupts/DMA, and richer error reporting.

These limitations do not mean that the basic UART protocol is incorrect. The frame format, bit order, baud timing, start/stop handling, FIFO status reporting, and CPU handshaking follow the normal UART method. The difference from a commercial UART is mainly scope: this design contains the essential mechanism in a form that students can read, simulate, and defend.

#### 6.9.15 How to verify the UART

Two levels of verification are used:

1. **AXI UART testbench (`tb_uart_axi_lite`)**  
   This checks the standalone `uart_axi_lite` top-level without a CPU. It exercises AXI reads and writes, UART serial TX/RX, FIFO order, status, and receive overflow.

2. **CPU-UART integration testbench (`tb_uart_cpu`)**  
   This checks the complete path from CPU instruction to I/O bus to UART and back to a CPU register.

When reading the waveform, check these events in order:

1. The CPU executes `OUT` to `F0`.
2. `tx` falls from 1 to 0 for the start bit.
3. Eight data bits appear, LSB first.
4. `tx` returns to 1 for the stop bit.
5. The external input sends a frame on `rx`.
6. RX valid becomes 1 after the complete frame.
7. The CPU reads the byte from `F0`.
8. RX valid clears.
9. The status read from `F1` matches the final transmitter/receiver state.


#### 6.9.16 One-line summary

The DSD-8 UART converts parallel CPU bytes into 115200-baud 8-N-1 serial frames for transmission, reconstructs received serial frames into parallel bytes, reports readiness through a status port, and uses handshaking so the CPU and serial hardware remain correctly synchronized.
## 7. UART Verilog Code Explanation
This section explains rtl/uart.v in the same order as the code. The purpose is that a student can open the file and explain what every block does during a viva or demonstration.
### 7.1 Parameters and Ports
The module declaration shows the configurable parameters and the CPU/serial interface:

```verilog
module uart #(
    parameter integer CLOCK_HZ = 50000000,
    parameter integer BAUD_RATE = 115200,
    parameter [7:0] DATA_PORT = 8'hF0,
    parameter [7:0] STATUS_PORT = 8'hF1
) (
    input wire clk,
    input wire reset,
    input wire [7:0] bus_port,
    input wire [7:0] bus_write_data,
    output reg [7:0] bus_read_data,
    input wire bus_read,
    input wire bus_write,
    output wire bus_ready,
    input wire rx,
    output reg tx
);
```

| Parameter | Default | Purpose |
|---|---:|---|
| `CLOCK_HZ` | `50000000` | System clock frequency in hertz |
| `BAUD_RATE` | `115200` | Serial bit rate; together with `CLOCK_HZ` sets the bit period |
| `DATA_PORT` | `8'hF0` | CPU-visible UART data port for transmit and receive |
| `STATUS_PORT` | `8'hF1` | CPU-visible UART status port |

| Port | Direction | Width | Purpose |
|---|---|---:|---|
| `clk` | Input | 1 bit | System clock |
| `reset` | Input | 1 bit | Resets the UART state and registers |
| `bus_port` | Input | 8 bits | CPU I/O port address |
| `bus_write_data` | Input | 8 bits | Byte supplied by the CPU for a write |
| `bus_read_data` | Output | 8 bits | Received data or UART status returned to the CPU |
| `bus_read` | Input | 1 bit | Indicates a CPU read transaction |
| `bus_write` | Input | 1 bit | Indicates a CPU write transaction |
| `bus_ready` | Output | 1 bit | Indicates whether the current I/O transaction can complete |
| `rx` | Input | 1 bit | Asynchronous serial receive line |
| `tx` | Output | 1 bit | Serial transmit line |

### 7.2 State Encoding and Internal Registers
The UART uses separate four-state finite-state machines (FSMs) for transmit and receive. Each FSM has its own 2-bit state register:

```verilog
localparam integer CLKS_PER_BIT = CLOCK_HZ / BAUD_RATE;

localparam [1:0] TX_IDLE = 2'd0;
localparam [1:0] TX_START = 2'd1;
localparam [1:0] TX_DATA = 2'd2;
localparam [1:0] TX_STOP = 2'd3;

localparam [1:0] RX_IDLE = 2'd0;
localparam [1:0] RX_START = 2'd1;
localparam [1:0] RX_DATA = 2'd2;
localparam [1:0] RX_STOP = 2'd3;
```

CLKS_PER_BIT converts baud rate into hardware counter cycles. Separate TX and RX state encodings allow the two directions to operate independently.

| FSM | State | Encoding | Function |
|---|---|---:|---|
| TX | `TX_IDLE` | `2'd0` | Wait for a CPU byte to transmit |
| TX | `TX_START` | `2'd1` | Hold the start bit low for one bit period |
| TX | `TX_DATA` | `2'd2` | Send eight data bits, least-significant bit first |
| TX | `TX_STOP` | `2'd3` | Hold the stop bit high, then return to idle |
| RX | `RX_IDLE` | `2'd0` | Wait for a possible start bit |
| RX | `RX_START` | `2'd1` | Confirm the start bit near its centre |
| RX | `RX_DATA` | `2'd2` | Sample and assemble eight data bits |
| RX | `RX_STOP` | `2'd3` | Check the stop bit and publish the received byte |

| Register group | Registers | Purpose |
|---|---|---|
| TX | `tx_state`, `tx_count`, `tx_bit`, `tx_shift`, TX FIFO pointers/count | Track transmit state, bit timing, and queued bytes |
| RX | `rx_meta`, `rx_sync`, `rx_state`, `rx_timer`, `rx_bit`, `rx_shift`, RX FIFO pointers/count, overflow | Synchronise RX, track receive progress, assemble bytes, and report FIFO state |

In hardware, these declared registers become flip-flops; the case statements implement next-state and control logic.
### 7.3 Ready and Read-Data Combinational Logic
The ready signal is combinational: a data read waits until the RX FIFO contains a byte, and a data write waits until the TX FIFO has at least one free slot. Status-port accesses and accesses to other ports complete immediately.

```verilog
assign bus_ready =
    (bus_read && bus_port == DATA_PORT && rx_fifo_count != 0) ||
    (bus_write && bus_port == DATA_PORT && tx_fifo_count < FIFO_DEPTH) ||
    (bus_read && bus_port == STATUS_PORT) ||
    (bus_write && bus_port == STATUS_PORT) ||
    ((bus_read || bus_write) &&
     bus_port != DATA_PORT && bus_port != STATUS_PORT);
```

This is combinational logic, not a clocked process. `bus_ready` changes as soon as the port, direction, or FIFO counts change. It prevents the CPU from reading an empty receiver or writing when the TX FIFO is full.

The read-data multiplexer also uses combinational logic:

```verilog
always @* begin
    bus_read_data = 8'h00;
    if (bus_port == DATA_PORT)
        bus_read_data = rx_fifo[rx_fifo_read_ptr];
    else if (bus_port == STATUS_PORT)
        bus_read_data = {5'b00000, rx_overflow,
                         rx_fifo_count != 0,
                         tx_fifo_count < FIFO_DEPTH};
end
```

The default assignment `bus_read_data = 8'h00` prevents an inferred latch. The multiplexer then selects received data for F0 or the three status bits for F1.

| Port | Read data |
|---|---|
| `DATA_PORT` (F0) | `rx_fifo[rx_fifo_read_ptr]` |
| `STATUS_PORT` (F1) | `{5'b00000, rx_overflow, rx_data, tx_space}` |
| Any other port | `8'h00` |
### 7.4 Transmitter always @(posedge clk) Block
The transmitter block is sequential logic, so its state and outputs change on clock edges. On reset it returns to `TX_IDLE`, clears the counter, bit index, and shift register, and drives `tx` high (the UART idle level).

At F0, a separate clocked block pushes `bus_write_data` into the TX FIFO when `tx_fifo_push` is true:

```verilog
assign tx_fifo_push = bus_write && bus_ready &&
                      bus_port == DATA_PORT;
```

In `TX_IDLE`, the FSM pops the oldest queued byte with `tx_fifo_pop`, copies it to `tx_shift`, drives `tx` low for the start bit, loads `tx_count` with `CLKS_PER_BIT-1`, and enters `TX_START`.

| State | Transmitter action |
|---|---|
| `TX_IDLE` | Keep TX high; pop the oldest TX-FIFO byte and begin the frame when one is available. |
| `TX_START` | Count down one bit period, then put `tx_shift[0]` on `tx`, shift the byte right, and enter `TX_DATA`. |
| `TX_DATA` | Output each following data bit at each counter expiry. After bit 7, drive `tx` high and enter `TX_STOP`. |
| `TX_STOP` | Hold the stop bit high for one bit period, then return to `TX_IDLE`. |

Non-blocking assignments (`<=`) are used for these clocked registers. Right-hand-side values are sampled from the current cycle, and register updates become visible after the clock edge.
### 7.5 Receiver always @(posedge clk) Block
The receiver synchronises the asynchronous RX pin through two flip-flops before the FSM uses it:

```verilog
rx_meta <= rx;
rx_sync <= rx_meta;
```

The FSM uses `rx_sync`, not the raw `rx` pin.

| State | Receiver action |
|---|---|
| `RX_IDLE` | A low `rx_sync` indicates a possible start bit. Load the counter for about half a bit period, compensating for the two synchroniser stages with `RX_SYNC_LATENCY`. |
| `RX_START` | Recheck near the start-bit centre. If the line is high, treat the edge as a glitch and return to idle; if it is low, accept the start bit. |
| `RX_DATA` | Sample one bit per bit period and shift it into the receive register. |
| `RX_STOP` | Check the stop bit. If it is high and RX FIFO space remains, push the assembled byte. |

The data bits are assembled least-significant bit first:

```verilog
rx_shift <= {rx_sync, rx_shift[7:1]};
```

After eight samples, the FSM enters RX_STOP. If the stop sample is high and the RX FIFO is not full, the completed byte is stored:

```verilog
rx_fifo[rx_fifo_write_ptr] <= rx_shift;
rx_fifo_write_ptr <= rx_fifo_write_ptr + 1'b1;
rx_fifo_count <= rx_fifo_count + 1'b1;
```

A successful CPU read from F0 advances the RX FIFO read pointer. The FIFO count determines whether another byte is available.
### 7.6 Parameter Check
```verilog
initial begin
    if (BAUD_RATE <= 0 || CLOCK_HZ < BAUD_RATE ||
        CLKS_PER_BIT < 4)
        $error("UART requires CLOCK_HZ/BAUD_RATE of at least four clocks");
end
```
This simulation-time check rejects impossible timing parameters. It does not create UART datapath hardware; it protects the design from a configuration in which a bit period is too short for the FSM and synchroniser to operate meaningfully.


## 8. UART Timing and CPU Integration
### 8.1 8N1 Frame Timing
For byte 0x48, ASCII H, the binary value is 01001000. UART transmits D0 first, so the wire order is 0, 0, 0, 1, 0, 0, 1, 0.
| Field | Idle | Start | D0 | D1 | D2 | D3 | D4 | D5 | D6 | D7 | Stop | Idle |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Line | 1 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 1 | 0 | 1 | 1 |
Figure 7 shows the same frame as a timing diagram. The falling edge from idle 1 to start 0 tells the receiver that a frame is beginning. The receiver then waits to the centre of the start bit and samples the eight data-bit centres before checking the stop bit.
<div align="center">

**Figure 7: UART 8N1 Timing Frame for `0x48` (`H`)**

<img src="./readme-all-pictures/readme-pictures/07-uart-frame.png" alt="UART 8N1 timing frame for byte 0x48" width="900">

<em>The timing shows idle, start bit, eight LSB-first data bits, stop bit, and return to idle.</em>

</div>
### 8.2 Baud-Rate Mismatch
Figure 8 illustrates why both sides must use the same baud rate. If one UART sends at 9600 baud and the other samples as though the rate were 19200 baud, the receiver samples at the wrong positions, reconstructs the wrong byte, and may see an invalid stop bit. In the present `uart.v`, an invalid stop bit prevents the byte from being pushed to the RX FIFO and no separate framing-error code is stored.
<div align="center">

**Figure 8: Baud-Rate Mismatch**

<img src="./readme-all-pictures/readme-pictures/08-baud-mismatch.png" alt="UART baud-rate mismatch sampling timing" width="900">

<em>Incorrect sampling positions can reconstruct the wrong byte and cause stop-bit validation to fail.</em>

</div>
### 8.3 CPU-UART Program
The CPU-UART integration program sends byte A6, receives byte 3C, reads UART status, and halts:

| Address | Machine code | Assembly | Purpose |
|---:|:---:|---|---|
| 0 | `12A6` | `LDI R1, A6` | Load the byte to transmit into R1 |
| 1 | `E3F0` | `OUT F0, R1` | Write A6 to the UART data port |
| 2 | `E4F0` | `IN R2, F0` | Wait for and read the received byte into R2 |
| 3 | `E6F1` | `IN R3, F1` | Read UART status into R3 |
| 4 | `F000` | `HLT` | Stop the CPU |

| Expected final state | Value | Meaning |
|---|---:|---|
| R1 | `A6` | Transmitted byte |
| R2 | `3C` | Received byte |
| R3 | `01` | TX FIFO has space and RX FIFO is empty after the received byte is read |
| Retired instructions | 5 | All program instructions completed |
| `halted` | 1 | CPU stopped at HLT |
### 8.4 Labelled tb_uart_cpu Timing
In the recorded accelerated EPWave run, the clock period is 10,000 ps and each UART bit lasts 160,000 ps.
| Time | Instruction / event | Explanation |
|---|---|---|
| 35,000 ps | FETCH `12A6` | Decoder prepares `LDI R1, A6` |
| 45,000 ps | EXECUTE completes | R1 becomes A6 |
| 55,000-75,000 ps | FETCH/complete `E3F0` | A6 enters the UART transmit path through port F0 |
| 85,000-1,685,000 ps | UART transmission | Start bit, LSB-first A6 data bits, and stop bit are sent |
| 1,690,000-3,215,000 ps | UART reception | Testbench sends 3C; receiver samples and stores the byte |
| 3,225,000 ps | `E4F0` completes | R2 becomes 3C |
| 3,255,000 ps | `E6F1` completes | R3 becomes status 01 |
| 3,275,000 ps | `F000` executes | `halted` becomes 1 |
| 3,285,000 ps | Retirement complete | Retire count reaches 5 |
The long interval before E4F0 completes is not a stuck CPU. It is the correct WAIT_IO interval while serial bits move one at a time and the RX FIFO does not yet contain a byte.

## 9. Verification and Testbenches
### 9.1 Verification Strategy
Verification proceeds from small blocks to the complete system:

- `tb_alu` proves arithmetic operations and flags.
- `tb_modules` proves individual CPU building blocks.
- `tb_dsd8` proves the baseline CPU with a small program.
- `tb_cpu_features` proves memory, compare/branch, I/O wait, and retirement.
- `tb_uart_axi_lite` proves the UART through its AXI4-Lite wrapper independently of the CPU.
- `tb_uart_cpu` proves the complete CPU-plus-UART system.

The testbenches are self-checking: a `PASS` message means their assertions completed, while `$fatal` reports a failed check. A waveform is complementary evidence that helps explain timing; it is not a substitute for the assertions. The available local test command is `make test` (Section 12).
### 9.2 EDA Playground Run Instructions
For a browser-based run, select Verilog with Icarus Verilog 12.0, place the required design files on the design side, place exactly one testbench on the testbench side, enable Open EPWave, and press Run. The testbench dump block used for an EPWave capture should name the active testbench, for example:
```verilog
initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_uart_cpu);
end
```
| Testbench | Design Side | Testbench / Program | Expected Result | EPWave Signals |
|---|---|---|---|---|
| **tb_alu** | `alu.v` | `tb_alu.v`; no hex program | Exhaustive ALU check PASS | opcode, operands, result, Z/N/C/V |
| **tb_modules** | Baseline CPU modules | `tb_modules.v`; embedded `features.hex` | Module checks PASS | PC, decoded fields, register data, flags, memory data |
| **tb_dsd8** | Baseline CPU | `tb_dsd8.v`; 120D, 1407, 8650, F000 | DSD-8 smoke test PASS | retire IR/data, retired, halted |
| **tb_cpu_features** | Baseline CPU | `tb_cpu_features.v`; `features.hex` | Memory, branch, I/O wait, retirement PASS | memory, flags, I/O ready/read/write |
| **tb_uart_axi_lite** | `uart.v` + `uart_axi_lite.v` | `tb_uart.v`; no hex program | AXI UART TX/RX/FIFO/status/overflow assertions | AXI AW/W/B/AR/R, RX, TX, status |
| **tb_uart_cpu** | Complete CPU + UART | `tb_uart_cpu.v`; 12A6, E3F0, E4F0, E6F1, F000 | CPU/UART integration PASS | peripheral port/data, RX/TX, retire count, halted |

For CPU testbenches that load a hex file, upload the matching file as well and make sure its path matches the `IMEM_FILE` argument. In the checked-in testbenches, those paths begin with `tests/`; EDA Playground may require preserving that folder path or changing it to match the uploaded filename.
### 9.3 Testbench Results
| Testbench | Status | Purpose | Main Checks |
|---|:---:|---|---|
| **tb_alu** | PASS | Prove every ALU operation and flag | 524,288 checks across 65,536 operand pairs |
| **tb_modules** | PASS | Prove core building blocks | PC, decoding, register access, flags, data-memory access |
| **tb_dsd8** | PASS | Prove the smallest complete CPU program | 120D/1407 load registers; 8650 produces R3=0A; F000 halts |
| **tb_cpu_features** | PASS | Exercise CPU features beyond the smoke test | Store/load, compare, branch, I/O wait, IN/OUT, retirement |
| **tb_uart_axi_lite** | PASS (reported) | Verify UART through AXI4-Lite, independently of the CPU | AXI transactions, TX/RX, FIFO ordering, status, overflow |
| **tb_uart_cpu** | PASS | Verify complete CPU-plus-UART system | OUT, RX wait, IN, status read, and halt |

The `tb_alu` count is exhaustive: eight ALU operations are each checked over all 256 x 256 operand pairs (8 x 65,536 = 524,288 checks). The AXI UART PASS is a reported project result; it was not rerun in this environment because Icarus Verilog is unavailable. The separate 80,000-random-pair result reported in Section 13 came from a historical run and is not a target in the checked-in Makefile.
### 9.4 EPWave Waveform Evidence
Each waveform below is shown separately so that its instructions, signals, and result are not mixed with another testbench.
#### `tb_dsd8` Waveform
Figure 9 repeats the baseline proof in the verification gallery. The retirement instruction sequence is 120D → 1407 → 8650 → F000, and the register-write data sequence is 0D → 07 → 0A.
<div align="center">

**Figure 9: `tb_dsd8` EPWave Verification**

<img src="./readme-all-pictures/readme-pictures/09-tb-dsd8-epwave-waveform.png" alt="tb_dsd8 EPWave verification waveform" width="900">

<em>Proves sequential LDI, LDI, XOR, and HLT execution, with final R3=0A and `halted=1`.</em>

</div>
#### `tb_cpu_features` Waveform
Figure 10 proves features that the smoke test does not reach: data-memory store/load, compare flags, a taken branch, I/O waiting, IN/OUT completion, retirement, and halt.
<div align="center">

**Figure 10: `tb_cpu_features` EPWave Verification**

<img src="./readme-all-pictures/readme-pictures/10-tb-cpu-features-epwave-waveform.png" alt="tb_cpu_features EPWave verification waveform" width="900">

<em>Proves memory access, compare/branch behaviour, I/O wait, retirement, and halt.</em>

</div>
#### Earlier Native-Bus UART Waveform
Figure 11 is an earlier UART-only capture from before the AXI4-Lite testbench replaced the contents of `tests/tb_uart.v`. It is useful for understanding the serial frame and native bus signals, but it is not a waveform from the current `tb_uart_axi_lite` test.
<div align="center">

**Figure 11: Earlier Native-Bus UART EPWave Capture**

<img src="./readme-all-pictures/readme-pictures/11-tb-uart-epwave-waveform.png" alt="Earlier native-bus UART EPWave capture" width="900">

<em>Asset filename: `11-tb-uart-epwave-waveform.png`. This historical capture shows the 6.050 ms-6.080 ms UART timing window, including transmitted A6, received 3C, and native UART status/ready activity. A current AXI-channel waveform has not yet been added.</em>

</div>
#### `tb_uart_cpu` Waveform
Figure 12 is the complete-system proof. Instruction E3F0 sends A6, E4F0 waits for and receives 3C, E6F1 reads status 01, and F000 halts the processor.
<div align="center">

**Figure 12: `tb_uart_cpu` EPWave Verification**

<img src="./readme-all-pictures/readme-pictures/12-tb-uart-cpu-epwave-waveform.png" alt="tb_uart_cpu EPWave verification waveform" width="900">

<em>Proves complete CPU-UART integration: A6 is transmitted, 3C enters R2, status 01 enters R3, and the CPU halts.</em>

</div>
User-supplied EPWave captures for tb_alu and tb_modules have not yet been added to this gallery. Their self-checking testbench results are recorded above; the missing items are waveform pictures, not missing PASS results.

## 10. Commercial Comparison: DSD-8 UART vs 16550 UART
The 16550 UART, represented by devices such as the PC16550D and Texas Instruments TL16C550 family, is a commercial UART chip designed to sit beside a microprocessor. The processor writes and reads its registers through a parallel bus, while the 16550 converts those bytes to and from a serial line.
Figure 13 shows why the commercial device is more complex: it contains register decoding, TX/RX FIFOs, shift registers, a programmable baud generator, interrupt logic, and modem/flow-control signals.
<div align="center">

**Figure 13: Commercial 16550 UART Architecture**

<img src="./readme-all-pictures/readme-pictures/20-commercial-16550-architecture.png" alt="Connected commercial 16550 UART architecture showing CPU register interface, TX and RX FIFOs and shift registers, baud generator, interrupt and modem control, and serial pins" width="900">

<em>Shows the complete transmit path (CPU register interface → THR → TX FIFO → TX shift register → SOUT) and receive path (SIN → RX shift register → RX FIFO → RBR → CPU), along with baud timing, interrupt, and modem-control connections.</em>

</div>

| Feature | DSD-8 UART | Commercial 16550 UART | Difference |
|---|---|---|---|
| **Purpose** | Educational UART integrated with the 8-bit CPU | Commercial chip beside many microprocessors | DSD-8 proves the concept; 16550 is a general product interface |
| **CPU interface** | Two IN/OUT ports: F0 data, F1 status | Full register map | 16550 is much more configurable |
| **Buffering** | 16-byte TX/RX FIFOs plus active shift registers | 16-byte TX/RX FIFOs with error flags | DSD-8 already tolerates short bursts; 16550 has richer control |
| **Baud rate** | Parameter-selected; 115200 baud at 50 MHz default | Programmable baud generator | 16550 adapts without RTL redesign |
| **Frame format** | Fixed 8N1 | 5-8 data bits, parity options, 1/1.5/2 stop bits | 16550 supports more legacy protocols |
| **Error reporting** | Latched RX FIFO overflow; invalid stop bits are discarded | Parity, framing, overrun, and break status | 16550 gives better fault diagnosis |
| **CPU notification** | Polling or WAIT_IO | Prioritised interrupts | 16550 lets the CPU do other work |
| **Flow control** | No RTS/CTS | Modem signals and auto RTS/CTS in TL16C550 versions | 16550 can control sender flow |
| **Diagnostics** | Testbenches and EPWave | Loopback and error simulation | 16550 has built-in product diagnostics |
| **Complexity** | Small, readable Verilog | Larger commercial design | DSD-8 is easier to explain; 16550 is easier to deploy |

The difference is mainly scope, not correctness. Both designs use idle-high line state, a start bit, LSB-first data, and a stop bit. The 16550 adds programmable timing and format, FIFOs, richer errors, interrupts, modem/flow control, and diagnostics for commercial systems.

Commercial reference: Texas Instruments TL16C550C.

## 11. Project Specification Summary

| Feature | Value |
|---|---|
| **Data width** | 8 bits |
| **Registers** | 8 general-purpose registers, R0-R7 |
| **Flags** | Z, N, C, V |
| **Program counter** | 9 bits |
| **Instruction memory** | 512 x 16-bit words; the checked-in CPU tests load programs from `tests/*.hex` |
| **Data memory** | 256 bytes |
| **I/O** | 256 ports reached through IN and OUT, with `io_ready` wait handshake |
| **Instructions** | 16 opcodes; MOV and NOT may be assembler aliases, not additional hardware opcodes |
| **Microarchitecture** | Multi-cycle FSM: FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, HALTED |
| **Speed** | 4 cycles normally; LD = 5; IN/OUT = 4 plus wait cycles |
| **UART** | 8N1, default 115200 baud at 50 MHz, 434 clocks/bit, ports F0/F1 |
| **Board outputs** | LEDs and seven-segment display through memory-mapped I/O |

## 12. Repository, Tools, and Running the Project
### 12.1 Folder Structure
```text
rtl/                         Processor, memory, I/O, and UART RTL
tests/                       Self-checking testbenches and hex programs
baseline/rtl/, baseline/tests/ CPU-only baseline design and tests
build/                       Compiled test outputs and generated waveforms
readme-pictures/             Project diagrams, waveforms, and screenshots
readme-all-pictures/         README image bundle
Makefile                     Targets for lint, test, all, wave, and clean
README.md                    This design report
PROJECT_REPORT.md            Project report
index.html                   Standalone DSD-8 project/demo page
```

The paths above describe this checkout. It does not contain `tb/`, `tools/`, `scripts/`, `sim/`, `examples/`, or `results/` directories; commands that refer to those paths are not runnable from this copy.

### 12.2 Tools Used

<div align="center">
<img src="https://brandlogos.sgp1.digitaloceanspaces.com/svg/logos/visual-studio-code.svg" alt="Visual Studio Code logo" width="105">
<img src="./readme-all-pictures/readme-pictures/14-eda-playground-official-logo.png" alt="EDA Playground logo" width="170">
<img src="https://upload.wikimedia.org/wikipedia/en/c/cb/Icarus_Verilog_logo2.png" alt="Icarus Verilog logo" width="105">
<img src="./readme-all-pictures/readme-pictures/29-yosyshq-logo.png" alt="Yosys Open Synthesis Suite logo" width="190">
<img src="./readme-all-pictures/readme-pictures/30-quartus-prime-tool-mark.svg" alt="Intel Quartus Prime Lite Edition tool mark" width="205">
<img src="./readme-all-pictures/readme-pictures/31-altera-fpga-tool-mark.svg" alt="Altera FPGA tool mark" width="205">
</div>

<p align="center"><em>Editor, simulator, synthesis, and FPGA implementation tools used or documented by this project. Quartus and Altera badges are project-made identifiers; the Yosys banner is from YosysHQ.</em></p>

| Tool | Needed for | Installation |
|---|---|---|
| **GNU Make** | Runs the targets defined in `Makefile` | Install with Git Bash/MSYS2 or use WSL on Windows |
| **Icarus Verilog 12.0** | Compiling and simulating Verilog | [Icarus Verilog](https://steveicarus.github.io/iverilog/) |
| **Verilator** | Optional lint check (`make lint`) | Install Verilator for your operating system |
| **GTKWave** | Optional VCD waveform viewer (`make wave`) | Install GTKWave for your operating system |
| **Yosys 0.72+113 (`yosys` CLI)** | RTL synthesis and Verilog netlist generation | [YosysHQ](https://yosyshq.net/yosys/) |
| **Google Colab** | Hosted notebook environment used for the separate Yosys synthesis and ASIC staging preparation | [Open Google Colab](https://colab.research.google.com/) |
| **Intel Quartus Prime 24.1 Lite / Altera FPGA tools** | Cyclone IV target synthesis, fitting, RTL viewing, and static timing analysis | Install the Quartus Prime Lite release that supports the target device |

Check that the command-line tools are available:

```sh
make --version
iverilog -V
vvp -V
verilator --version
yosys -V
```

The `yosys` command-line program is the tool used for RTL synthesis. It is not a Makefile target; `make test` and `make lint` cover simulation and lint, while the Yosys netlist and synthesis evidence are documented in Section 12.5. Google Colab provided the hosted notebook environment for the separate ASIC-staging preparation described in Section 12.6. Quartus Prime is the FPGA-specific implementation tool used for the project; the target device is an Intel Cyclone IV E from the Altera FPGA family.

On Windows, use Git Bash/MSYS2 or WSL with GNU Make and Icarus installed. The Makefile uses POSIX shell commands such as `mkdir -p`, so plain PowerShell is not the supported shell for its targets.

### 12.3 Quick Start
From the project root, run the checked-in self-checking testbenches:

```sh
make test
```

The command builds six testbench executables in `build/` and runs them. Run it from the project root because the CPU testbenches load files using paths such as `tests/program.hex`.

### 12.4 Step-by-Step Flow
The Makefile is the source of truth for the commands and source-file lists:

| Goal | Command | What it does |
|---|---|---|
| Run all six self-checking testbenches | `make test` | Compiles and runs the AXI UART test (`tb_uart_axi_lite`), `tb_alu`, `tb_modules`, `tb_dsd8`, `tb_cpu_features`, and `tb_uart_cpu` |
| Lint the CPU RTL | `make lint` | Runs Verilator with `dsd8_cpu` as the top module |
| Run lint and tests | `make all` | Depends on both `lint` and `test` |
| Generate the CPU-UART waveform | `make wave` | Rebuilds/runs `tb_uart_cpu` with VCD dumping enabled |
| Remove generated build outputs | `make clean` | Removes the `build/` directory |

After `make wave`, open the generated waveform with:

```sh
gtkwave build/tb_uart_cpu.vcd
```

The Makefile does not assemble source programs or run a golden simulator/conformance suite. The current checked-in testbenches use the hex files already in `tests/`; the broader assembler and trace-comparison results in Section 13 are historical project results, not commands supplied by this checkout.

### 12.5 Yosys Synthesis
The complete DSD-8 CPU and UART design was synthesized with Yosys 0.72+113 (git sha1 `9e486d9dc`, GNU x86_64-w64-mingw32-g++ 15.2.1). Synthesis translates the behavioral Verilog RTL into a gate/netlist representation so that structural correctness and synthesis support can be checked independently of Icarus simulation.

The recorded synthesis output is stored in [`dsd8_uart_netlist.v`](./dsd8_uart_netlist.v). This netlist is a generated implementation artifact: it contains Yosys parameterized modules, internal wires, and simplified RTL structures rather than the source-code hierarchy. The synthesis succeeded and produced a synthesized Verilog module for the UART and the CPU-memory components represented in the design.

Figure 19 shows the Yosys schematic/netlist view after synthesis. The diagram exposes the actual synthesized connections, register-like structures, control logic, and datapath interconnections. It is evidence that Yosys accepted the Verilog hierarchy and lowered the design into a structural representation.

<div align="center">

**Figure 19A: Yosys RTL-to-Netlist Process**

<img src="./readme-all-pictures/readme-pictures/25-yosys-rtl-synthesis.svg" alt="Yosys RTL synthesis process" width="900">

<em>RTL parsing, hierarchy elaboration, optimization, technology-independent mapping, and netlist generation are distinct synthesis stages.</em>

</div>

<div align="center">

**Figure 19: Yosys Synthesis Schematic**

<img src="./readme-all-pictures/readme-pictures/21-yosys-synthesis-schematic.png" alt="Yosys synthesis schematic for the DSD-8 CPU and UART" width="900">

<em>Asset filename: `21-yosys-synthesis-schematic.png`. Yosys-generated synthesized view showing the connected CPU, memory, UART, and register/control structures.</em>

</div>

#### Synthesis Metrics Summary (`dsd8_top`)

| Module | Wires | Cells | Share of Total Cells | Notes |
|---|---:|---:|---:|---|
| `data_memory` | 1,603 | 6,994 | 83.9% | Biggest area/cell driver (DFF-mapped RAM) |
| `dsd8_cpu` | 174 | 506 | 6.1% | Parameterized CPU wrapper |
| `alu` | 132 | 341 | 4.1% | Arithmetic and logic datapath |
| `register_file` | 75 | 295 | 3.5% | General-purpose register bank |
| `instr_memory` | 11 | 68 | 0.8% | Parameterized instruction ROM/memory |
| `control_unit` | 46 | 52 | 0.6% | Control FSM and decode logic |
| `prog_counter` | 16 | 48 | 0.6% | PC and increment logic |
| `dsd8_top` | 36 | 34 | 0.4% | Top-level glue plus `uart_peripheral` stub |
| `flags_reg` | 5 | 4 | <0.1% | Status flags |
| `instr_decoder` | 10 | 0 | 0.0% | Folded/optimized out in this pass |
| `io_bus` | 12 | 0 | 0.0% | Pass-through/optimized out in this pass |
| **Design hierarchy total** | **2,120** | **8,332** | **100%** | Excludes blackboxed `uart` internals |

The listed module cell counts sum to 8,342, which is 10 more than the supplied hierarchy total of 8,332. Confirm the per-module counts or total against the original Yosys report before treating these metrics as final.

**Synthesis scope:**

| Item | Recorded Check |
|---|---|
| **Synthesizer** | Yosys 0.72+113 |
| **Input** | DSD-8 RTL, including the integrated CPU, memory, I/O, and UART hierarchy |
| **Output** | `dsd8_uart_netlist.v` |
| **Result** | RTL successfully elaborated and synthesized into a Verilog netlist |
| **Purpose** | Structural/synthesis validation and preparation for implementation-oriented analysis |

This recorded Yosys synthesis is distinct from both the OpenLane ASIC staging flow in Section 12.6 and the target-specific Quartus FPGA compilation in Section 12.7. Yosys alone does not claim FPGA resource utilization, pin assignment, timing closure, or operation on a physical board.

### 12.6 OpenLane ASIC Staging and CI Verification

The ASIC hand-off and GitHub Actions workflow shown here are maintained in the companion `dsd8-cpu-openlane` repository, separate from this local checkout. The screenshots document that repository's workflow and its run history; the `config.json`, workflow, and report files listed below are not present in this checkout.

#### Yosys synthesis baseline in Google Colab

A separate Yosys run in Google Colab used `dsd8_top` as the top module and generated the synthesis statistics and netlist used for the ASIC staging work. The staged UART interface was blackboxed with a Verilog stub so the CPU hierarchy could be synthesized without including the full UART implementation. This is a staging boundary, not a claim that the UART was synthesized into the ASIC netlist.

The reported baseline is 8,332 cells and 2,120 wires. `data_memory` is the primary cell-count driver at 6,994 cells (about 83.9%), since it is implemented as DFF-mapped RAM. A dedicated SRAM macro is a possible future optimization; it has not been implemented in this project. The per-module breakdown and the 10-cell discrepancy in the supplied report are shown in the Yosys metrics table above.

#### OpenLane configuration hand-off

The companion repository's `config.json` stages the design for the `sky130A` PDK with these settings:

| Setting | Staged value | Purpose |
|---|---|---|
| Design name | `dsd8_top` | Selects the processor system top |
| Clock port / period | `clk` / `40.0 ns` | Sets a 25 MHz target clock |
| `FP_CORE_UTIL` | `30` | Sets the target core utilization |
| `PL_TARGET_DENSITY_PCT` | `38` | Sets the target placement density |
| `SYNTH_BLACKBOX_MODULES` | `["uart"]` | Keeps UART internals outside this staging netlist |

#### GitHub Actions staging checks

The companion workflow, `.github/workflows/gds.yml`, is configured to run on pushes to `main` and on manual `workflow_dispatch`. Its current checks:

1. Check out the repository with `actions/checkout@v4`.
2. Verify the expected RTL/configuration files and their paths, including `dsd8_top.v`, `uart.v`, and `config.json`.
3. Check that Docker is available and inspect runner disk space.
4. Fail normally when a check fails; the workflow does not use `|| true` to hide errors.

<div align="center">

**Figure 19B: OpenLane GitHub Actions Workflow**

<img src="./readme-all-pictures/readme-pictures/32-openlane-github-actions-workflow.png" alt="GitHub view of the OpenLane gds.yml workflow file" width="1000">

<em>The screenshot shows the workflow triggers and repository/Docker/disk verification steps.</em>

</div>

The hosted OpenLane/GDSII run is currently deferred: the reported runner could not pull `ghcr.io/efabless/openlane2:latest` because the registry returned `not found`. Therefore, a green run in the workflow history means the configured staging checks passed; it does not mean OpenLane completed placement and routing or produced GDSII.

<div align="center">

**Figure 19C: GitHub Actions Run History for OpenLane Staging**

<img src="./readme-all-pictures/readme-pictures/33-openlane-github-actions-runs.png" alt="GitHub Actions workflow run history showing successful and failed verification attempts" width="1000">

<em>The latest displayed run is green, while earlier iterations show failed checks. The current workflow validates staging prerequisites, not GDSII generation.</em>

</div>

<div align="center">

**Figure 19D: OpenLane Layout Viewer Snapshot**

<img src="./readme-all-pictures/readme-pictures/35-openlane-layout-view.png" alt="OpenLane layout viewer screenshot showing the staged DSD-8 design layout" width="900">

<em>This supplied screenshot shows a layout-view snapshot. It is included as visual project evidence and does not by itself establish that the hosted workflow completed placement and routing or generated GDSII.</em>

</div>

The reported companion-repository artifacts are `reports/stat.log` (raw Yosys statistics), `reports/synth_netlist.v` (synthesized Verilog netlist), `config.json` (OpenLane settings), and `.github/workflows/gds.yml` (CI checks). They are not included in this local checkout.

### 12.7 Quartus FPGA Compilation and Timing
In addition to the independent Yosys synthesis check, the complete `dsd8_top` design was compiled with **Intel Quartus Prime 24.1std.0 Lite Edition** for the **Intel Cyclone IV E EP4CE22F17C7** device. The top-level design contains the 8-bit Harvard CPU, data and instruction memories, I/O routing, and memory-mapped UART. Quartus therefore performed a target-specific RTL synthesis, fitting, and timing-analysis flow rather than only translating Verilog into a technology-independent netlist.

The recorded compilation completed successfully with **0 errors**. The RTL Viewer view in Figure 20 shows the generated hardware structure and net connections after Quartus elaboration. A reader can follow buses such as `bus_port`, `bus_write_data`, `bus_read_data`, UART `rx`/`tx`, reset, clock, and the CPU retirement outputs through the hierarchical view.

<div align="center">

**Figure 20: Quartus Prime RTL Viewer for `dsd8_top`**

<img src="./readme-all-pictures/readme-pictures/26-quartus-rtl-viewer.png" alt="Quartus RTL Viewer showing the dsd8_top FPGA implementation" width="900">

<em>Quartus RTL Viewer representation of the synthesized `dsd8_top` hierarchy and connected input, output, UART, and retirement structures.</em>

</div>

#### 12.7.1 FPGA Resource Utilization
The resource summary demonstrates that the design is compact for a complete CPU-plus-UART implementation:

| Resource Metric | Used | Available | Utilization |
|---|---:|---:|---:|
| **Total Logic Elements (LEs)** | 223 | 22,320 | **< 1%** |
| **Registers / Flip-Flops** | 99 | 22,320 | **< 1%** |
| **I/O Pins** | 32 | 154 | **21%** |
| **Memory Bits** | 0 | 608,256 | **0%** |
| **Embedded 9-bit Multipliers** | 0 | 132 | **0%** |
| **Phase-Locked Loops (PLLs)** | 0 | 4 | **0%** |

The small logic-element count is significant because it shows that the complete processor datapath, control logic, and UART fit on a small fraction of the EP4CE22F17C7 fabric. Approximately 99% of the logic elements remain available for an expanded peripheral set, accelerators, or additional memory.

The 32 I/O pins include the clock/reset boundary and processor, UART, and peripheral-facing signals. The report does not show embedded memory or multiplier usage because the selected implementation realizes the represented storage and arithmetic using the programmable logic available in this device/report configuration.

#### 12.7.2 Static Timing Analysis
Quartus static timing analysis was evaluated under the **Slow 1200 mV 85C** timing model. A slow/cold operating condition is useful for engineering margin because it represents one of the process, voltage, and temperature corners used to estimate worst-case delays.

| Clock Domain | Target Constraint | Achieved `Fmax` | Restricted `Fmax` | Status |
|---|---:|---:|---:|---|
| **`clk`** | 50.00 MHz (20.0 ns) | **79.79 MHz** | **79.79 MHz** | **MET** |

The timing margin is:

```text
Maximum achieved clock frequency = 79.79 MHz
Required operating frequency     = 50.00 MHz
Frequency margin                 = 29.79 MHz

Required period                  = 20.00 ns
Maximum permitted period        = 12.53 ns approximately
```

The 79.79 MHz result means the reported critical path has enough margin to operate at the 50 MHz system clock and also indicates possible additional frequency headroom within the recorded corner. However, this is a static-analysis result, not evidence of a board-level demonstration. A real board test would additionally verify clock generation, reset behavior, pin constraints, UART external voltage levels, signal integrity, and measured runtime behavior.

#### 12.7.3 Engineering Interpretation
Three conclusions can be drawn from the Quartus compilation:

1. **Synthesis compatibility:** The RTL is accepted by a mainstream FPGA implementation tool and no compile errors are reported.
2. **Resource efficiency:** The design is small in the selected Cyclone IV device; the 223 LE result leaves substantial spare fabric.
3. **Timing feasibility:** A 50 MHz target is not the limiting condition according to the reported Slow 1200 mV 85C analysis, because 79.79 MHz is reported as the achieved/restricted maximum.

The result does not prove every pin assignment or board peripheral operation. The final FPGA confidence level requires the target's constraint file, fitted design, measured UART pin behavior, and board demo. Those items should be labelled as implementation evidence, not inferred only from a successful compile.

### 12.8 Quartus Top-Level Comparison: CPU, UART, and AXI4-Lite

The same FPGA family was used to examine three different design scopes. Changing the Quartus **top-level entity** matters: synthesis retains logic reachable from that entity and can remove unused logic. Selecting `uart` directly keeps its TX and RX FIFO logic in the compiled design, while selecting `uart_axi_lite` includes the AXI-to-UART bridge. Selecting `dsd8_top` instead shows the CPU, memory-mapped I/O, and UART connected as a complete system. These are complementary implementation views, not three measurements of an identical circuit.

| Quartus top-level entity | What is included | Why compile it this way |
|---|---|---|
| `dsd8_top` | DSD-8 CPU, memories, I/O path, and integrated UART | Checks the processor-plus-peripheral system hierarchy and its 50 MHz system clock target. |
| `uart` | The UART core, including its TX/RX FIFOs and native 8-bit bus | Measures the peripheral itself without unrelated CPU logic, and avoids pruning FIFO logic that the CPU design might not exercise or expose. |
| `uart_axi_lite` | AXI4-Lite-facing control logic plus the existing UART core | Checks the standalone bus-adapted IP boundary and the logic added to translate AXI transfers to native UART reads and writes. |

#### 12.8.1 RTL Viewer Evidence

The RTL Viewer screenshots below show the elaborated logic for each selected top level. They are useful for understanding hierarchy and checking that the intended blocks and interfaces appear in the design. An RTL Viewer screenshot is **not** a substitute for the Quartus compilation summary, fitter resource report, timing report, pin assignments, or a test on a physical board.

<div align="center">

**Figure 21: Standalone UART Selected as the Quartus Top Level**

<img src="./readme-all-pictures/readme-pictures/27-quartus-uart-top-level.png" alt="Quartus RTL Viewer netlist for the UART core selected as the top-level design" width="900">

<em>The standalone view exposes the UART core's internal transmit and receive FIFO/control logic for peripheral-focused implementation analysis.</em>

</div>

<div align="center">

**Figure 22: AXI4-Lite UART Wrapper in the Quartus RTL Viewer**

<img src="./readme-all-pictures/readme-pictures/28-quartus-axi-lite-top-level.png" alt="Quartus RTL Viewer showing the uart_axi_lite AXI register and handshake logic" width="900">

<em>The wrapper view shows registered AXI address, data, response, and read-channel logic around the UART connection.</em>

</div>

<div align="center">

**Figure 23: Integrated `dsd8_top` CPU and UART System**

<img src="./readme-all-pictures/readme-pictures/26-quartus-rtl-viewer.png" alt="Quartus RTL Viewer showing the DSD-8 CPU connected to the integrated UART peripheral" width="900">

<em>The integrated view shows the CPU connected to the UART peripheral and the surrounding I/O handshake and data paths.</em>

</div>

#### 12.8.2 AXI4-Lite UART Register Bridge

The `uart_axi_lite` wrapper presents the UART through the five AXI4-Lite channels: write address (`AW`), write data (`W`), write response (`B`), read address (`AR`), and read data (`R`). It captures the write address and data independently, issues a native UART bus transaction after both are available, and returns a response after the UART reports ready. Reads similarly wait for the UART bus transaction to complete before returning the byte as a zero-extended 32-bit value.

| AXI byte address | Native UART port | Function |
|---:|---:|---|
| `0x0` | `0xF0` | Write a TX byte or read/consume the oldest RX byte. |
| `0x4` | `0xF1` | Read the UART status byte. |

The mapping is implemented using address bits `[3:2]`; addresses in each corresponding four-byte window select the same UART register. Writes use only `WDATA[7:0]`, and reads return the UART byte in `RDATA[7:0]` with the upper 24 bits zero. **Current RTL limitation:** `WSTRB` is present on the interface but is not used to qualify byte writes. Integrators should use full-word strobes for writes unless the wrapper is updated to honor byte enables.

The self-checking testbench in `tests/tb_uart.v` exercises status reads, RX FIFO ordering, TX serial frames, and the overflow flag through AXI transactions. Its checks expect status `0x07` when the RX FIFO is full and overflow has occurred, then `0x05` after draining the FIFO while the sticky overflow bit remains set. This describes the assertions present in the testbench; run the test locally to establish a fresh PASS for the checked-out source.

#### 12.8.3 Reported Quartus Results

The following values were supplied for the three Quartus runs. The images above are RTL Viewer captures; the numerical resource and timing values should be treated as **reported compilation results**, not values independently readable from those screenshots. Preserve and publish the matching Quartus `.rpt`/compilation-summary files alongside these figures if you want readers to reproduce and audit each number.

| Top-level design | Target device | Logic elements | Registers | I/O pins | Reported worst-case `Fmax` |
|---|---|---:|---:|---:|---:|
| `dsd8_top` | Cyclone IV E `EP4CE22F17C7` | 223 | 99 | 32 | 79.79 MHz at 85°C slow corner; 50 MHz target |
| `uart` | Cyclone IV E `EP4CE22F17C7` | 604 | 380 | 31 | 123.09 MHz at 85°C slow corner; 134.32 MHz reported at 0°C |
| `uart_axi_lite` | Cyclone IV E `EP4CE22F17C7` | 652 | 418 | 94 | 181.00 MHz on `s_axi_aclk` at 85°C slow corner |

The AXI wrapper run is reported as 48 additional logic elements and 38 additional registers compared with the standalone UART run. This is the observed difference between two separate fitted top-level results, not a separately isolated measurement of just the wrapper's incremental cost. Likewise, the `Fmax` values are per-configuration static timing results: the integrated CPU, UART-only, and AXI-wrapped designs have different logic and I/O boundaries, so their frequencies should not be read as a direct, controlled performance comparison. `Fmax` is a timing-analysis estimate; it does not prove that the design was programmed into a board or demonstrated at that frequency.

The practical outcome is a documented progression from checking the complete CPU/peripheral system, to isolating the UART for peripheral sizing, to exposing that UART behind a processor-standard bus interface. Each configuration answers a different engineering question and provides a useful basis for later SoC integration.

## 13. Results and Known Limitations
### 13.1 Recorded Results

The table distinguishes checks available in this checkout from results recorded during the broader project. Historical aggregate results are retained for context, but their original runner/log directories are not present here. Re-run the checked-in suite with `make test` to verify the current source.

| Check | Result |
|---|---|
| **Checked-in ALU test** | 524,288 exhaustive checks: 8 operations x all 65,536 operand pairs |
| **Broader recorded unit-test suite** | 18 / 18 PASS; historical aggregate, not the six testbenches run by the current Makefile |
| **Historical random ALU run** | 80,000 random + 200 corner pairs, 0 errors; separate from the checked-in exhaustive `tb_alu` |
| **Historical conformance suite** | 42 / 42 traces identical; conformance runner and programs are not included in this checkout |
| **Historical UART system suite** | 15 / 15 PASS; the current Makefile runs the AXI UART and CPU-integrated UART testbenches |
| **Yosys synthesis** | PASS; Yosys 0.72+113 generated `dsd8_uart_netlist.v` from the DSD-8 RTL |
| **Quartus FPGA compilation** | PASS; Cyclone IV EP4CE22F17C7 compilation completed with 223 LEs, 99 registers, and 0 errors |
| **Cyclone IV timing analysis** | 79.79 MHz achieved/restricted `Fmax` at 50 MHz target under Slow 1200 mV 85C |
| **Quartus standalone UART** | Reported: 604 LEs, 380 registers, 123.09 MHz at 85°C slow corner (134.32 MHz reported at 0°C); detailed reports are not included |
| **Quartus AXI4-Lite UART** | Reported: 652 LEs, 418 registers, 94 I/O pins, 181.00 MHz at 85°C slow corner; detailed reports are not included |
| **Multiply 13 x 7** | 51 instructions, 212 cycles, LEDs = `0x5B` (`91`) |
| **UART echo demonstration** | CPU echoed "Hi!" in a separate recorded demo; the checked-in integration test instead transmits `A6` and receives `3C` |
Figure 17 summarises the recorded verification counts in one chart.
<div align="center">

**Figure 17: Verification Summary**

<img src="./readme-all-pictures/readme-pictures/16-verification-summary.png" alt="DSD-8 verification summary chart" width="900">

<em>Recorded unit-test, conformance, ALU, and UART verification results.</em>

</div>
Figure 18 shows the DSD-8 project/demo page replaying a recorded simulation. It is a teaching aid; the Verilog testbenches and waveforms remain the verification evidence.
<div align="center">

**Figure 18: DSD-8 Lab Web Application**

<img src="./readme-all-pictures/readme-pictures/17-integrated-cpu-and-uart-page.png" alt="DSD-8 Lab integrated CPU and UART page" width="900">

<em>Recorded simulation replay with integrated CPU and UART status activity.</em>

</div>
To view the standalone page, open `index.html` from the project root in a browser. It does not require the absent `scripts/`, `frontend/`, or `backend/` directories.
### 13.2 Known Limitations
- The official T01-T40 tests were not available, so the local suite is the team's own implementation.
- The broader historical assembler, golden-model, and conformance workflow is not included in this repository snapshot.
- Historical aggregate results cannot be reproduced from `results/logs/` here because that directory is not present.
- Pin constraints and board-level demonstration should be verified separately from the recorded Quartus compile and timing result.
- The UART has 16-byte TX/RX FIFOs, but no interrupt threshold or DMA interface.
- The UART frame format is fixed **8N1**.
- The UART has no parity, interrupt, RTS/CTS flow control, or separate error-status register.
- EPWave pictures for `tb_alu` and `tb_modules` still need to be added.

## 14. Troubleshooting
| Problem | Cause and Fix |
|---|---|
| **`make` is not recognized** | Install GNU Make; on Windows, run the Makefile from Git Bash/MSYS2 or WSL rather than plain PowerShell. |
| **`iverilog` or `vvp` is not recognized** | Install Icarus Verilog and ensure its `bin` directory is on `PATH`. |
| **`make test` cannot find a hex file** | Run the command from the project root. Testbench paths such as `tests/program.hex` are relative to the current working directory. |
| **`$readmemh` reports a missing file** | Check the `IMEM_FILE` path and run location; do not launch the simulator from `build/`. |
| **No VCD file appears** | Run `make wave`; it compiles with `DUMP_WAVE` and writes `build/tb_uart_cpu.vcd`. |
| **`gtkwave` is not recognized** | Install GTKWave or open the VCD with another compatible waveform viewer. |
| **UART `IN F0` appears to wait** | This is expected until a complete valid frame is pushed into the RX FIFO. |
| **UART byte is lost** | The RX FIFO can overflow if software drains it too slowly. Read F0 promptly and check overflow status. |
| **UART receives garbage** | Confirm matching baud rate and 8N1 framing at both ends; also check that RX is idle high between frames. |
| **An older script mentioned in this report cannot be found** | This checkout does not contain the historical assembler, golden-model, conformance, or `scripts/` runners; use the targets in the checked-in `Makefile`. |

## 15. Credits
Course specification and project framework: Dr Asim Samejo, Digital System Design course.
Design, verification, and documentation: Israr Ali, Amir Qurban, and Usama bin Adam (TeamIsrar), Sukkur IBA University.
Tools used for the checked-in RTL workflow: Icarus Verilog, Verilator, GNU Make, and GTKWave; EDA Playground/EPWave was also used for browser-based simulations and waveform captures.
Additional historical materials may be described in earlier project records, but are not part of this repository snapshot.

## 16. Project Video

[Watch the DSD-8 project video on YouTube](https://youtu.be/mTZ5tzQYOZk).

## 17. Project Simulator

[Open the DSD-8 project simulator](https://tight-mountain-6c2c.amirchachar239.workers.dev/).
