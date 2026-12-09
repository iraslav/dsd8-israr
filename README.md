# DSD-8: 8-Bit Harvard Microprocessor with Integrated UART

| Project detail | Information |
|---|---|
| **Course** | Digital System Design (Senior Undergraduate Elective), End-of-Semester Design Project |
| **University** | Sukkur IBA University |
| **Instructor** | Dr. Asim Samejo |
| **Team** | **TeamIsrar** |

## How to Read This Report

This README is arranged as a design report. It first introduces the project and the complete processor architecture. The instruction set architecture (ISA) is then explained before any timing diagram, so every instruction in a waveform can be decoded by the reader.

After the ISA, the CPU baseline and first timing waveform are explained instruction by instruction. The UART follows in three stages: hardware design, Verilog implementation, and timing/testbench evidence. Verification, comparison with a commercial UART, operating instructions, limitations, and troubleshooting follow in that order.

> **Reading convention:** every technical figure has a numbered caption. The text before a figure identifies what to inspect; the text after it explains what the figure proves.

## Contents

1. [Introduction](#1-introduction)
2. [Development Process](#2-development-process)
3. [Whole Project Architecture](#3-whole-project-architecture)
4. [Instruction Set Architecture (ISA)](#4-instruction-set-architecture-isa)
5. [Baseline CPU and First Timing Waveform](#5-baseline-cpu-and-first-timing-waveform)
6. [UART Hardware Design](#6-uart-hardware-design)
7. [UART Verilog Code Explanation](#7-uart-verilog-code-explanation)
8. [UART Timing and CPU Integration](#8-uart-timing-and-cpu-integration)
9. [Verification and Testbenches](#9-verification-and-testbenches)
10. [Commercial Comparison: DSD-8 UART vs 16550 UART](#10-commercial-comparison-dsd-8-uart-vs-16550-uart)
11. [Project Specification Summary](#11-project-specification-summary)
12. [Repository, Tools, and Running the Project](#12-repository-tools-and-running-the-project)
13. [Results and Known Limitations](#13-results-and-known-limitations)
14. [Troubleshooting](#14-troubleshooting)
15. [Credits](#15-credits)

> **Source location:** place this file in the project root, beside `rtl/`, `tb/`, and `tools/`. Image paths are relative to that folder.

## 1. Introduction

DSD-8 is an 8-bit Harvard microprocessor written in Verilog. It has separate instruction and data memories, eight general-purpose registers, four condition flags, memory-mapped input/output ports, and an integrated UART for serial communication.
The project was not built only to make a processor that appears to work. Its central idea is proof by simulation: the same program is run on the Verilog design and on a golden reference simulator, and the instruction-by-instruction traces must match. Unit testbenches, conformance programs, UART system tests, waveforms, and lint checks provide the remaining evidence.
### 1.1 Project Objectives

**The design objectives were to:**

- implement a complete 16-instruction, 16-bit-instruction processor in synthesizable-style Verilog;
- separate the processor into understandable modules with one responsibility each;
- prove the CPU first as a baseline, without depending on UART behaviour;
- add a UART as a memory-mapped peripheral using the existing IN and OUT instructions;
- verify the design using self-checking testbenches, golden traces, and EPWave timing diagrams; and
- document the design so another student can follow the flow from ISA to waveform.

### 1.2 Team and Module Ownership

| Member | Discipline | Semester | Modules Owned |
|---|---|:---:|---|
| **Israr Ali** (Team Lead) | Computer Systems Engineering | 7th | `prog_counter`, `instr_memory`, `instr_decoder` |
| **Amir Qurban** | Computer Systems Engineering | 7th | `register_file`, `alu`, `flags_reg` |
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
| **Specification** | ISA, module names, ports, and trace format fixed | Written design contract |
| **Architecture** | Datapath, memories, control FSM, and I/O map planned | Architecture diagram |
| **Modules** | PC, memories, decoder, registers, ALU, flags, control, and I/O bus implemented | Unit testbenches |
| **Baseline CPU** | Processor integrated without UART dependencies | Baseline programs and waveforms |
| **Verification** | Golden traces and conformance programs compared with the DUT | Matching retirement traces |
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
| **Verification** | Golden simulator, DUT trace, unit tests, conformance tests, and waveforms |
Figure 2 shows the complete instruction path. Read it from left to right: an instruction is fetched, decoded, controlled, executed through the datapath or memory/I/O path, and finally retired for trace comparison.
<div align="center">

**Figure 2: Complete DSD-8 Architecture**

<img src="./readme-all-pictures/readme-pictures/18-whole-project-architecture.svg" alt="DSD-8 whole-project architecture" width="900">

<em>The diagram shows instruction fetch, decode, control, datapath, data memory, I/O bus, UART, and retirement-trace generation.</em>

</div>
### 3.1 Architecture Walkthrough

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
| **Retirement** | Records PC, instruction, writes, and flags for trace comparison |
Most instructions take four clock cycles. LD takes five, while IN and OUT take four cycles plus any wait cycles needed by the selected peripheral. This is why io_ready is part of the architecture: a slow device can hold the CPU in the MEM/IO state without changing the instruction or losing its place.
### 3.2 Simulation Inside the Architecture
Simulation follows the same path as the hardware. The assembler creates program.hex; the golden simulator creates gold.trace; the Verilog testbench runs the DUT and creates dut.trace; finally, the two traces are compared. A trace line records the sequence, PC, instruction, register write, memory write, and flags for one retired instruction.
### 3.3 Instruction Execution States

| State | Meaning |
|---|---|
| **FETCH** | The program counter selects an instruction from instruction memory |
| **DECODE** | The decoder extracts opcode, registers, immediate value, address, condition, direction, and port |
| **EXECUTE** | The control unit selects the operation and the ALU or control path produces its result |
| **MEM/IO** | Data memory or a peripheral is accessed; `io_ready` can hold the CPU here |
| **WRITEBACK** | Register, flag, or memory results are committed and recorded |
| **NEXT / HALTED** | The PC advances or branches, or the CPU enters HALTED after HLT |
The retirement trace is written only after the architectural state has been updated. Therefore, a trace line is a receipt for a completed instruction, not merely evidence that the instruction was fetched.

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
| `0xF0` | **UART_DATA** | IN / OUT | OUT sends a byte; IN reads the received byte and clears `RX_VALID` |
| `0xF1` | **UART_STATUS** | IN | Bit 1: `RX_VALID`; Bit 0: `TX_READY` |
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
In a baseline simulation, a program is loaded into instruction memory, the CPU fetches and executes it cycle by cycle, and the testbench records one retirement line for every completed instruction. Comparing that trace with the golden trace checks the PC sequence, register writes, memory writes, and flags together, rather than checking only the final answer.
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
### 5.3 Baseline Smoke Program and EPWave Proof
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
### 5.4 I/O Wait Timing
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
| **Transmit storage** | One 8-bit shift register; a new byte is accepted only when TX is idle |
| **Receive storage** | One 8-bit received-byte register plus `rx_valid` flag |
| **CPU synchronisation** | `bus_ready` handshake; CPU waits when TX is busy or RX data is not valid |
| **Reset state** | TX line idle high, both FSMs idle, counters cleared, `rx_valid=0` |
### 6.2 Hardware Block Diagram
Figure 6 separates the UART into its CPU side and serial-pin side. On the CPU side, data moves as a complete byte through F0, and status is read through F1. Inside the UART, the transmitter and receiver are independent finite-state machines, so transmission and reception can progress at the same time. On the pin side, only one bit is present at a time.
<div align="center">

**Figure 6: DSD-8 UART Hardware Architecture**

<img src="./readme-all-pictures/readme-pictures/19-uart-architecture.svg" alt="DSD-8 UART hardware architecture" width="900">

<em>The CPU accesses parallel data and status through ports F0 and F1. Independent TX and RX FSMs convert between parallel bytes and timed serial bits on the TX and RX pins.</em>

</div>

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
| **RX data/valid register** | Stores the completed byte and records whether software has read it |
| **Status logic** | Produces `{6'b000000, rx_valid, tx_ready}` |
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
### 6.4 Transmitter Hardware

The transmitter is controlled by `tx_state`, `tx_count`, `tx_bit`, and `tx_shift`.

| TX State | TX Line | Hardware Action | Next State |
|---|:---:|---|---|
| **TX_IDLE** | 1 | Wait for a CPU write to F0; load `bus_write_data` into `tx_shift` | TX_START |
| **TX_START** | 0 | Hold the start bit for one bit period | TX_DATA |
| **TX_DATA** | Current data bit | Output `tx_shift[0]`, shift right, and repeat for 8 bits | TX_STOP after bit 7 |
| **TX_STOP** | 1 | Hold the stop bit for one bit period | TX_IDLE |
The byte is shifted right because UART sends the least-significant bit first. After tx_shift[0] has been placed on the TX line, {1'b0, tx_shift[7:1]} moves the next data bit into position 0.
tx_ready is true only in TX_IDLE. Consequently, the CPU cannot overwrite a byte that is still being transmitted. If software executes OUT F0 while TX is busy, bus_ready remains low and the CPU waits.
### 6.5 Receiver Hardware

The receiver is controlled by `rx_state`, `rx_count`, `rx_bit`, `rx_shift`, `rx_data`, and `rx_valid`. Because external RX is asynchronous to the CPU clock, it first passes through synchroniser flip-flops `rx_meta` and `rx_sync`. This reduces metastability risk when the serial line changes near a clock edge.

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
When a valid stop bit is seen and the previous byte has already been read, rx_shift is copied to rx_data and rx_valid becomes 1. Reading port F0 returns rx_data and clears rx_valid. If another byte completes while rx_valid is still 1, the new byte is not stored; this is the main buffering limitation of the present one-byte receiver.
### 6.6 Status and Bus Handshake
**Status port F1:**

| Bit 7 | Bit 6 | Bit 5 | Bit 4 | Bit 3 | Bit 2 | Bit 1 | Bit 0 |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| 0 | 0 | 0 | 0 | 0 | 0 | **RX_VALID** | **TX_READY** |

- `TX_READY=1`: transmitter is idle and can accept a byte.
- `RX_VALID=1`: a received byte is waiting in `rx_data`.
> **Status examples:**
>
> - After reset: `01` means TX is ready and no received byte is waiting.
> - After receive: `03` can indicate RX_VALID=1 and TX_READY=1.
> - After the CPU reads F0: `RX_VALID` clears.
The `bus_ready` signal completes the hardware/software contract:

| CPU Operation | Ready Condition | Reason |
|---|---|---|
| **Read F0** | `rx_valid=1` | Wait until a complete byte exists |
| **Write F0** | `tx_ready=1` | Do not overwrite the active TX shift register |
| **Read F1** | Always ready | Status can be inspected at any time |
| **Write F1** | Always ready, but no state changes | F1 status is read-only |
| **Access another port** | Ready from the UART point of view | Another peripheral owns that port |
This handshake is why an IN instruction can appear to take a long time in a waveform. The CPU is not stuck; it is correctly waiting for serial bits to arrive.
### 6.7 Reset and Limitations
On a rising clock edge with reset=1, the transmitter returns to TX_IDLE, the TX pin returns to idle 1, the receiver returns to RX_IDLE, counters and shift registers clear, and rx_valid clears.
The present UART intentionally remains small and explainable. It has fixed 8N1 format, parameter-selected baud timing, no parity generation/checking, no interrupt output, no RTS/CTS flow control, no TX FIFO, and only one received-byte register. A framing problem is handled by not marking the byte valid when the stop bit is wrong; there is no separate framing-error status register in uart.v.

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
| TX | `tx_state`, `tx_count`, `tx_bit`, `tx_shift` | Track transmit state, bit timing, bit index, and outgoing byte |
| RX | `rx_meta`, `rx_sync`, `rx_state`, `rx_count`, `rx_bit`, `rx_shift`, `rx_data`, `rx_valid` | Synchronise RX, track receive progress, assemble the byte, and indicate valid data |

In hardware, these declared registers become flip-flops; the case statements implement next-state and control logic.
### 7.3 Ready and Read-Data Combinational Logic
The ready signal is combinational: a data read waits until a byte is valid, and a data write waits until the transmitter is idle. Status-port accesses and accesses to other ports complete immediately.

```verilog
assign tx_ready = (tx_state == TX_IDLE);

assign bus_ready =
    (bus_read && bus_port == DATA_PORT && rx_valid) ||
    (bus_write && bus_port == DATA_PORT && tx_ready) ||
    (bus_read && bus_port == STATUS_PORT) ||
    (bus_write && bus_port == STATUS_PORT) ||
    ((bus_read || bus_write) &&
     bus_port != DATA_PORT && bus_port != STATUS_PORT);
```

This is combinational logic, not a clocked process. bus_ready changes as soon as the port, direction, rx_valid, or tx_ready changes. It prevents the CPU from reading an empty receiver or writing into a busy transmitter.

The read-data multiplexer also uses combinational logic:

```verilog
always @* begin
    bus_read_data = 8'h00;
    if (bus_port == DATA_PORT)
        bus_read_data = rx_data;
    else if (bus_port == STATUS_PORT)
        bus_read_data = {6'b000000, rx_valid, tx_ready};
end
```

The default assignment bus_read_data = 8'h00 prevents an inferred latch. The multiplexer then selects received data for F0 or the two status bits for F1.

| Port | Read data |
|---|---|
| `DATA_PORT` (F0) | `rx_data` |
| `STATUS_PORT` (F1) | `{6'b000000, rx_valid, tx_ready}` |
| Any other port | `8'h00` |
### 7.4 Transmitter always @(posedge clk) Block
The transmitter block is sequential logic, so its state and outputs change on clock edges. On reset it returns to `TX_IDLE`, clears the counter, bit index, and shift register, and drives `tx` high (the UART idle level).

In `TX_IDLE`, it waits for this condition:

```verilog
if (bus_write && bus_ready && bus_port == DATA_PORT)
```

When this condition is true, the CPU byte is copied into `tx_shift`, `tx` is driven low for the start bit, the baud counter is loaded with `CLKS_PER_BIT-1`, and the FSM enters `TX_START`.

| State | Transmitter action |
|---|---|
| `TX_IDLE` | Accept a byte when the CPU writes to F0 and `bus_ready` is high. |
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
| `RX_STOP` | Check the stop bit. If it is high and no unread byte is pending, publish the byte and assert `rx_valid`. |

The data bits are assembled least-significant bit first:

```verilog
rx_shift <= {rx_sync, rx_shift[7:1]};
```

After eight samples, the FSM enters RX_STOP. If the stop sample is high and rx_valid is low, the completed byte is stored:

```verilog
rx_data <= rx_shift;
rx_valid <= 1'b1;
```

A successful CPU read from F0 clears rx_valid, making the one-byte receive register available for the next frame.
### 7.6 Parameter Check
initial begin
    if (BAUD_RATE <= 0 || CLOCK_HZ < BAUD_RATE ||
        CLKS_PER_BIT < 4)
        $error("UART requires CLOCK_HZ/BAUD_RATE of at least four clocks");
end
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
Figure 8 illustrates why both sides must use the same baud rate. If one UART sends at 9600 baud and the other samples as though the rate were 19200 baud, the receiver samples at the wrong positions, reconstructs the wrong byte, and may see an invalid stop bit. In the present uart.v, an invalid stop bit prevents rx_valid from being set; there is no separate error-register output.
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
| R3 | `01` | TX_READY=1 and RX_VALID=0 after the received byte is read |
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
The long interval before E4F0 completes is not a stuck CPU. It is the correct WAIT_IO interval while serial bits move one at a time and rx_valid has not yet been set.

## 9. Verification and Testbenches
### 9.1 Verification Strategy
Verification proceeds from small blocks to the complete system:

- `tb_alu` proves arithmetic operations and flags.
- `tb_modules` proves individual CPU building blocks.
- `tb_dsd8` proves the baseline CPU with a small program.
- `tb_cpu_features` proves memory, compare/branch, I/O wait, and retirement.
- `tb_uart` proves the UART independently of the CPU.
- `tb_uart_cpu` proves the complete CPU-plus-UART system.
A run is accepted only when both forms of evidence agree: the self-checking PASS message proves the checks passed, and EPWave shows the timing and values that produced the result.
### 9.2 Exact Run Instructions
Select Verilog with Icarus Verilog 12.0, place the design on the design side, place exactly one testbench on the testbench side, enable Open EPWave, and press Run. The testbench must contain a dump block that names itself:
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
| **tb_uart** | UART design | `tb_uart.v`; no CPU hex | UART TX/RX/status PASS | bus port/data, RX, TX, status, ready |
| **tb_uart_cpu** | Complete CPU + UART | `tb_uart_cpu.v`; 12A6, E3F0, E4F0, E6F1, F000 | CPU/UART integration PASS | peripheral port/data, RX/TX, retire count, halted |
### 9.3 Testbench Results
| Testbench | Status | Purpose | Main Checks |
|---|:---:|---|---|
| **tb_alu** | PASS | Prove every ALU operation and flag | 524,288 checks across 65,536 operand pairs |
| **tb_modules** | PASS | Prove core building blocks | PC, decoding, register access, flags, data-memory access |
| **tb_dsd8** | PASS | Prove the smallest complete CPU program | 120D/1407 load registers; 8650 produces R3=0A; F000 halts |
| **tb_cpu_features** | PASS | Exercise CPU features beyond the smoke test | Store/load, compare, branch, I/O wait, IN/OUT, retirement |
| **tb_uart** | PASS | Verify UART independently of the CPU | Transmit A6, receive 3C, status and ready handshake |
| **tb_uart_cpu** | PASS | Verify complete CPU-plus-UART system | OUT, RX wait, IN, status read, and halt |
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
#### `tb_uart` Waveform
Figure 11 isolates the UART from the CPU. It shows byte A6 being transmitted, byte 3C being received, and the status/ready behaviour changing as the serial frames progress.
<div align="center">

**Figure 11: `tb_uart` EPWave Verification**

<img src="./readme-all-pictures/readme-pictures/11-tb-uart-epwave-waveform.png" alt="tb_uart EPWave verification waveform" width="900">

<em>Proves transmission of A6, reception of 3C, and correct status/ready signalling.</em>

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

<img src="./readme-all-pictures/readme-pictures/20-commercial-16550-architecture.svg" alt="Commercial 16550 UART architecture" width="900">

<em>Shows the CPU register interface, TX/RX FIFOs, shift registers, programmable baud generation, interrupts, modem control, and serial pins.</em>

</div>

| Feature | DSD-8 UART | Commercial 16550 UART | Difference |
|---|---|---|---|
| **Purpose** | Educational UART integrated with the 8-bit CPU | Commercial chip beside many microprocessors | DSD-8 proves the concept; 16550 is a general product interface |
| **CPU interface** | Two IN/OUT ports: F0 data, F1 status | Full register map | 16550 is much more configurable |
| **Buffering** | One TX shift register and one RX byte register | 16-byte TX/RX FIFOs with error flags | 16550 tolerates longer software delays |
| **Baud rate** | Parameter-selected; 115200 baud at 50 MHz default | Programmable baud generator | 16550 adapts without RTL redesign |
| **Frame format** | Fixed 8N1 | 5-8 data bits, parity options, 1/1.5/2 stop bits | 16550 supports more legacy protocols |
| **Error reporting** | Invalid stop bit prevents `rx_valid` | Parity, framing, overrun, and break status | 16550 gives better fault diagnosis |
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
| **Instruction memory** | 512 x 16-bit words, loaded from `program.hex` |
| **Data memory** | 256 bytes |
| **I/O** | 256 ports reached through IN and OUT, with `io_ready` wait handshake |
| **Instructions** | 16 opcodes; MOV and NOT are assembler shortcuts where supported |
| **Microarchitecture** | Multi-cycle FSM: FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, HALTED |
| **Speed** | 4 cycles normally; LD = 5; IN/OUT = 4 plus wait cycles |
| **UART** | 8N1, default 115200 baud at 50 MHz, 434 clocks/bit, ports F0/F1 |
| **Board outputs** | LEDs and seven-segment display through memory-mapped I/O |

## 12. Repository, Tools, and Running the Project
### 12.1 Folder Structure
```text
rtl/                  Verilog design files for the processor and UART
tb/                   Testbenches, including the conformance harness
tb/wave/              Testbenches that write VCD waveform files
sim/peripherals.v     Reference peripherals for the conformance harness
tools/dsd8asm.py      Assembler: .asm -> .hex
tools/dsd8sim.py      Golden simulator: .hex -> gold.trace
tests/conformance/    Sample conformance programs
tests/extended/       Extended conformance programs
examples/             Example programs
scripts/              Test runners and helper scripts
results/logs/         Recorded test logs
results/examples/     Recorded waveforms and traces
simulation/waveforms/ Recorded waveform pictures
documentation/        Diagrams, charts, team photos, and web screenshots
docs/                 Architecture and verification documentation
frontend/, backend/   Optional DSD-8 Lab web application
reports/              PDF report and Word guide
Makefile              Shortcuts for lint, test, and conformance runs
```
### 12.2 Tools Used
<img src="./readme-all-pictures/readme-pictures/13-vs-code-official-logo.svg" alt="Visual Studio Code official logo" width="140">
<p><em><strong>Figure 14:</strong> Visual Studio Code logo. VS Code was used for writing, organizing, and reviewing Verilog, testbenches, and project files.</em></p>
<div align="center">

**Figure 15: EDA Playground**

<img src="./readme-all-pictures/readme-pictures/14-eda-playground-official-logo.png" alt="EDA Playground logo" width="260">

<em>Browser-based simulation and EPWave waveform inspection environment.</em>

</div>
<img src="./readme-all-pictures/readme-pictures/15-icarus-verilog-logo.png" alt="Icarus Verilog logo" width="140">
<p><em><strong>Figure 16:</strong> Icarus Verilog logo. Icarus Verilog 12.0 was used for compiling and simulating the Verilog design and self-checking testbenches.</em></p>
| Tool | Needed for | Installation |
|---|---|---|
| **Python 3.8+** | Assembler, golden model, and test runners | [python.org](https://www.python.org/) |
| **Icarus Verilog 12.0** | Compiling and simulating Verilog | [Icarus Verilog](https://steveicarus.github.io/iverilog/) |
| **GTKWave** | Viewing waveforms | Included with the Windows Icarus installer or install separately |
| **Verilator** | Optional lint checks | Ubuntu: `sudo apt install verilator` |
| **Node.js 18+** | Optional DSD-8 Lab web app | [nodejs.org](https://nodejs.org/) |
Check that the tools are available:
```sh
python --version
iverilog -V
vvp -V
gtkwave --version
```
### 12.3 Quick Start
From the project root:
```powershell
# Windows
scripts\test.ps1
```

```sh
# Linux / macOS
bash scripts/test.sh
```
This runs the unit testbenches and conformance programs. It prints ALL PASSED, or SOME TESTS FAILED and exits with code 1.
### 12.4 Step-by-Step Flow
#### Assemble a Program
```sh
python tools/dsd8asm.py examples/08_loop.asm -o program.hex --listing program.lst
```
`program.hex` holds one 16-bit word per line. `program.lst` shows each address, word, and source line.

#### Make the Reference Trace
```sh
python tools/dsd8sim.py program.hex --trace gold.trace
```

#### Simulate the Verilog Design
```sh
iverilog -g2005 -o sim.vvp rtl/dsd8_cpu.v rtl/prog_counter.v rtl/instr_memory.v rtl/instr_decoder.v rtl/register_file.v rtl/alu.v rtl/flags_reg.v rtl/data_memory.v rtl/control_unit.v rtl/io_bus.v sim/peripherals.v tb/tb_dsd8.v
vvp -n sim.vvp
```

#### Compare the Traces
```powershell
# Windows
fc dut.trace gold.trace
```

```sh
# Linux / macOS
diff dut.trace gold.trace && echo IDENTICAL
```
No differences means the processor did exactly what the reference model did. Each trace line has ten fields: sequence, PC, instruction, register-write enable/address/data, memory-write enable/address/data, and flags.

#### Unit Tests
```sh
python scripts/run_unit_tests.py
```
Every testbench prints TESTBENCH: PASS or TESTBENCH: FAIL.

#### Random ALU Test
```sh
iverilog -g2005 -o alu.vvp rtl/alu.v tb/tb_alu.v
vvp -n alu.vvp
```
The recorded random test checks 10,000 random operand pairs for each of the eight ALU operations, plus corner pairs.

#### Conformance Suite
```sh
python scripts/run_conformance_fixed.py --suite all
python scripts/run_conformance_fixed.py --suite official
python scripts/run_conformance_fixed.py --suite extended
```
Use run_conformance_fixed.py, not the supplied run_conformance.py (see Troubleshooting).

#### Look at Waveforms
```sh
iverilog -g2005 -o cpu.vvp rtl/alu.v rtl/control_unit.v rtl/data_memory.v rtl/dsd8_cpu.v rtl/flags_reg.v rtl/instr_decoder.v rtl/instr_memory.v rtl/io_bus.v rtl/prog_counter.v rtl/register_file.v sim/peripherals.v tb/wave/tb_cpu_wave.v
vvp -n cpu.vvp +maxcycles=20000
gtkwave wave.vcd
```

#### UART Tests
```sh
iverilog -g2005 -o uart.vvp rtl/*.v tb/tb_uart_system.v
vvp -n uart.vvp
```

#### Lint
```sh
verilator --lint-only -Wall --top-module dsd8_top rtl/*.v
```

## 13. Results and Known Limitations
### 13.1 Recorded Results
| Check | Result |
|---|---|
| **Verilator lint (-Wall)** | Clean |
| **Unit testbenches** | 18 / 18 PASS in the recorded suite |
| **Random ALU test** | 80,000 random + 200 corner pairs, 0 errors |
| **Conformance suite** | 42 / 42 traces identical |
| **UART system tests** | 15 / 15 PASS in the recorded suite |
| **Multiply 13 x 7** | 51 instructions, 212 cycles, LEDs = `0x5B` (`91`) |
| **UART echo** | CPU echoed "Hi!" through the UART |
Figure 17 summarises the recorded verification counts in one chart.
<div align="center">

**Figure 17: Verification Summary**

<img src="./readme-all-pictures/readme-pictures/16-verification-summary.png" alt="DSD-8 verification summary chart" width="900">

<em>Recorded unit-test, conformance, ALU, and UART verification results.</em>

</div>
Figure 18 shows the optional DSD-8 Lab web application replaying a recorded simulation. It is a teaching aid; the Verilog testbenches and traces remain the verification evidence.
<div align="center">

**Figure 18: DSD-8 Lab Web Application**

<img src="./readme-all-pictures/readme-pictures/17-integrated-cpu-and-uart-page.png" alt="DSD-8 Lab integrated CPU and UART page" width="900">

<em>Recorded simulation replay with integrated CPU and UART status activity.</em>

</div>
To run the optional web application:
scripts\setup.ps1
scripts\run.ps1
Then open the local address printed by the run script in a browser.
### 13.2 Known Limitations
- The official T01-T40 tests were not available, so the local suite is the team's own implementation.
- Some recorded numbers come from `results/logs/` because the final-report PC blocked Icarus Verilog.
- The assembler and golden model were rerun separately.
- No FPGA synthesis or board test has been performed.
- The UART has one received-byte register and no TX/RX FIFO.
- The UART frame format is fixed **8N1**.
- The UART has no parity, interrupt, RTS/CTS flow control, or separate error-status register.
- EPWave pictures for `tb_alu` and `tb_modules` still need to be added.

## 14. Troubleshooting
| Problem | Cause and Fix |
|---|---|
| **Every DUT trace line is NOP** | Use `run_conformance_fixed.py`; the supplied runner cannot set the nested `imem.IMAGE` parameter under Icarus |
| **iverilog is not recognized** | Icarus is missing from PATH; add `C:\iverilog\bin` or reinstall it with PATH setup |
| **Windows blocks iverilog.exe** | Device Guard or application control is blocking it; use another PC or the recorded results |
| **$readmemh cannot open program.hex** | Run `vvp` from the folder containing `program.hex`, or embed the words for EDA Playground |
| **python opens the Microsoft Store** | Install Python from python.org and disable the Microsoft Store app execution alias |
| **Trace lines are shifted** | `retire_*` is sampled early or late; retirement must pulse after state update |
| **Flags lag one instruction** | The trace reads flags before the flag register updates |
| **BCS/BCC branch incorrectly** | DSD-8 uses C=1 for no borrow |
| **CMP corrupts a register** | CMP must not assert register write; it only updates flags |
| **ST writes the wrong value** | Address comes from rs1; stored value comes from the source-register field |
| **I/O instruction appears stuck** | Check `bus_ready`: TX may be busy or RX data may not yet be valid |
| **Data-memory reads return x** | Clear data memory at reset/startup |
| **First instruction runs twice or is skipped** | Check PC updates during reset release |
| **Signed comparison fails near 0x80** | Use `N != V` for signed less-than |
| **SHR 0x80 gives 0xC0** | SHR must shift in zero, not use arithmetic sign extension |
| **It simulates but will not synthesize** | Give every combinational output a default value to avoid inferred latches |
| **UART receives garbage** | Both UARTs must use the same baud rate, frame format, and clock parameter |
| **UART byte is lost** | Software did not read F0 before the next received frame; the receiver has only one byte register |

## 15. Credits
Specification, assembler, golden simulator, harness, and sample programs: Dr Asim Samejo, Digital System Design course.
Design, verification, and documentation: Israr Ali, Amir Qurban, and Usama bin Adam (TeamIsrar), Sukkur IBA University.
Open-source tools: Icarus Verilog, Verilator, GTKWave, Python, Node.js, and React.
Full details are available in project_final_report.html, including design decisions, verification, demonstrations, defence questions, specification deviations, and source listings.
