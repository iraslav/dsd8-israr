# DSD-8: 8-Bit Harvard Microprocessor with Integrated UART

**Course:** Digital System Design (Senior Undergraduate Elective), End-of-Semester Design Project, Sukkur IBA University  
**Instructor:** Dr Asim Samejo  
**Team:** TeamIsrar

## Contents

1. [Introduction](#1-introduction)
2. [Development Process](#2-development-process)
3. [Whole Project Architecture](#3-whole-project-architecture)
4. [ISA Cheat Sheet](#4-isa-cheat-sheet)
5. [Baseline: Definition, Architecture and Waveform](#5-baseline-definition-architecture-and-waveform)
6. [UART Architecture, Timing Diagrams and Testbenches](#6-uart-architecture-timing-diagrams-and-testbenches)
7. [Project Specification and Feature Summary](#7-project-specification-and-feature-summary)
8. [Folder Structure](#8-folder-structure)
9. [Tools Used](#9-tools-used)
10. [Quick Start](#10-quick-start-run-every-test-with-one-command)
11. [Step by Step](#11-step-by-step)
12. [Results](#12-results-recorded-icarus-verilog-120-run-2026-12-01)
13. [Pictures](#13-pictures)
14. [Troubleshooting](#14-troubleshooting)
15. [Credits](#15-credits)

> Place this file in the project root, the folder that contains `rtl/`, `tb/`, and `tools/`. Image links are relative to that folder.

## 1. Introduction

DSD-8 is an 8-bit Harvard microprocessor written in Verilog, developed as an end-of-semester Digital System Design project at Sukkur IBA University. It has separate instruction and data memories, eight general-purpose registers, four condition flags, memory-mapped input/output ports, and an integrated UART for serial communication.

The project was not built only to make a processor that appears to work. Its central idea is proof by simulation: the same program is run on the Verilog design and on a golden reference simulator, and the instruction-by-instruction traces must match. Unit testbenches, conformance programs, UART system tests, waveforms, and lint checks provide the remaining evidence.

Read this README in the same order in which the project was developed: development process, complete architecture, CPU-only baseline, then UART timing and testbenches. Later sections cover the folder layout, commands, ISA, recorded results, troubleshooting, and credits.

### Meet the Team

| Member | Discipline | Semester | Modules Owned |
|---|---|---:|---|
| Israr Ali (Team Lead) | Computer Systems Engineering | 7th | `prog_counter`, `instr_memory`, `instr_decoder` |
| Amir Qurban | Computer Systems Engineering | 7th | `register_file`, `alu`, `flags_reg` |
| Usama bin Adam | Electrical Engineering | 7th | `data_memory`, `control_unit`, `io_bus` |

<p align="center">
  <img src="readme-pictures/01-israr-ali.png" alt="Israr Ali" width="220">
  <img src="readme-pictures/02-amir-qurban.png" alt="Amir Qurban" width="220">
  <img src="readme-pictures/03-usama-bin-adam.png" alt="Usama bin Adam" width="220">
</p>

## 2. Development Process

The design was developed from the specification outward, rather than by writing one large Verilog file and debugging it at the end. Each stage produced evidence that could be checked before the next stage depended on it.

| Stage | What Was Produced |
|---|---|
| 1. Specification | ISA, module names, ports, and trace format fixed |
| 2. Architecture | Datapath, memories, control FSM, and I/O map planned |
| 3. Modules | PC, memories, decoder, registers, ALU, flags, control, and I/O bus |
| 4. Baseline CPU | Processor integrated and checked without UART dependencies |
| 5. Verification | Unit tests, golden traces, and conformance programs |
| 6. UART | Serial TX/RX, status, baud selection, and error reporting |
| 7. System Proof | UART tests, waveforms, lint, documentation, and recorded results |

- Understand the specification: instruction formats, opcode meanings, flag rules, memory sizes, I/O ports, and the retirement-trace format.
- Divide the processor into modules so failures can be isolated to a specific responsibility.
- Build and test the baseline before UART behavior is used as evidence.
- Compare against a golden model instruction by instruction.
- Add the UART as a peripheral using ordinary `IN` and `OUT` instructions.
- Record test counts, traces, waveforms, and known limitations with the project.

## 3. Whole Project Architecture
DSD-8 is a multi-cycle Harvard processor. A 9-bit program counter addresses a 512-word instruction memory; each instruction is 16 bits. Data uses a separate 256-byte memory. The decoder extracts the opcode and operands, the control unit selects the operation, the register file supplies values, and the ALU and flags register produce arithmetic results and condition flags.
### Architecture Overview

| Architecture Part | Contents |
Program
program.hex — 16-bit instructions
Fetch path
Program counter → instruction memory → instruction decoder
Control
Control unit + multi-cycle FSM: FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, HALTED
Datapath
Register file R0–R7, ALU, flags Z/N/C/V
Data path
256-byte data memory for load and store instructions
I/O path
I/O bus with io_ready handshake; switches, buttons, LEDs, display, timer and UART
UART
TX/RX serial pins, 8N1 frame, oversampling, status and errors
Verification
Golden simulator, DUT trace, unit tests, conformance tests and waveforms
### Architecture Simulation Map
Follow one instruction from program memory to retirement. The labels show what moves, which module owns it, and where the UART joins the processor.
![Whole project architecture diagram](readme-pictures/18-whole-project-architecture.svg)
Diagram labels: Program counter · 9-bit PC address · Instruction memory · 512 × 16-bit words · Decoder · Opcode + operands · Control unit · Control signals + FSM · Register file · R0–R7, 8-bit · ALU · Result + Z N C V · Data memory · 256 bytes · I/O bus · IN / OUT ports · io_ready handshake · UART · TX serial output · RX serial input · Retirement and trace · PC, instruction, writes and flags recorded · Instruction path → decode → control → datapath → memory/I/O → retirement
### Labelled Architecture Simulation
1. Program counter — The PC holds the address of the next 16-bit instruction.
2. Instruction memory — The selected instruction word is read from the 512-word instruction memory.
3. Decoder — The decoder separates opcode, register fields, immediate value, address, condition, direction and port.
4. Control unit — The control unit and FSM decide whether this instruction writes a register, flags or memory, uses I/O, jumps, branches or halts.
5. Register file — The register file supplies operand values and receives the final writeback.
6. ALU and flags — The ALU calculates the result and produces zero, negative, carry and overflow flags.
7. Data memory — Load and store instructions access the separate 256-byte data memory.
8. I/O bus — IN and OUT instructions reach peripherals through the io_ready handshake.
9. UART — The UART converts a parallel CPU byte into a timed serial frame and converts received serial bits back into a byte.
10. Retirement — The completed instruction is recorded with its PC, encoding, writes and flags for trace comparison.
Interactive controls in README.html: Previous · Next · Reset.
Most instructions take four clock cycles. LD takes five, while IN and OUT take four cycles plus any wait cycles needed by the selected peripheral. This is why the io_ready handshake is part of the architecture: a slow device can hold the CPU in the MEM/IO state without changing the instruction or losing its place.
### The `io_ready` Handshake
![I/O handshake](readme-pictures/04-i-o-handshake.png)
The CPU talks to the slow test port 0x40. While io_ready is low the CPU waits in the MEM/IO state and nothing else changes. It continues on the first clock edge where io_ready is high.
### Simulation Inside the Architecture
Simulation follows the same path as the hardware. The assembler creates program.hex; the golden simulator creates gold.trace; the Verilog testbench runs the DUT and creates dut.trace; finally, the two traces are compared. A trace line records the sequence, PC, instruction, register write, memory write, and flags for one retired instruction.
### Step Through One Instruction
FETCH — The program counter selects an instruction from instruction memory.
DECODE — The decoder extracts the opcode, registers, immediate value, address, condition, direction and port fields.
EXECUTE — The control unit selects the operation and the ALU or control path produces its result.
MEM/IO — Data memory or a peripheral is accessed when the instruction needs it; io_ready can hold the CPU here.
WRITEBACK — The register, flags or memory result is committed and the retirement trace can be recorded.
NEXT / HALTED — The PC moves to the next instruction, jumps or branches, or the CPU enters HALTED after HLT.
Interactive controls in README.html: Previous · Next · Reset.
How to read the simulation: FETCH obtains the instruction, DECODE identifies the operation and operands, EXECUTE performs the ALU or control decision, MEM/IO accesses data memory or a peripheral when required, and WRITEBACK commits the result. The retirement trace is written only after the architectural state has been updated.

## 4. ISA Cheat Sheet
Bit 15 is on the left. d = destination register, a = rs1, b = rs2, s = source register, i = 8-bit immediate, t = 9-bit address, c = condition, p = port.
Op
Instruction
Bits
Flags
0
NOP
0000 000 0 00000000
none
1
LDI rd, imm
0001 ddd 0 iiiiiiii
none
2
LD rd, [rs1]
0010 ddd aaa 000000
none
3
ST [rs1], rs2
0011 sss aaa 000000
none
4
ADD rd, rs1, rs2
0100 ddd aaa bbb 000
Z N C V
5
SUB rd, rs1, rs2
0101 ddd aaa bbb 000
Z N C V
6
AND rd, rs1, rs2
0110 ddd aaa bbb 000
Z N, C=V=0
7
OR rd, rs1, rs2
0111 ddd aaa bbb 000
Z N, C=V=0
8
XOR rd, rs1, rs2
1000 ddd aaa bbb 000
Z N, C=V=0
9
SHL rd, rs1
1001 ddd aaa 000 000
Z N C, V=0
A
SHR rd, rs1 (logical)
1010 ddd aaa 000 000
Z N C, V=0
B
CMP rs1, rs2 (no register written)
1011 000 aaa bbb 000
Z N C V
C
JMP addr
1100 000 ttttttttt
none
D
Bcc addr
1101 ccc ttttttttt
none
E
IN rd, port
1110 ddd 0 pppppppp
none
E
OUT port, rs
1110 sss 1 pppppppp
none
F
HLT
1111 000 0 00000000
none
Branch conditions: BEQ Z=1, BNE Z=0, BCS C=1, BCC C=0, BMI N=1, BPL N=0, BVS V=1, BVC V=0.
After CMP a, b: equal means Z=1; unsigned a >= b means C=1 (no borrow); signed a < b means N is not equal to V.
### Port Map
Port
Name
Direction
Meaning
0x00
SWITCHES
IN
the 8 slide switches
0x01
BUTTONS
IN
5 push buttons in bits 4..0
0x02
LEDS
OUT
the 8 LEDs
0x10 / 0x11
SEG_VALUE / SEG_ENABLE
OUT
seven-segment value and digit enables
0x20
UART_TX
OUT
byte to send (ignored while busy)
0x21
UART_RX
IN
received byte (reading clears RX_VALID)
0x22
UART_STATUS
IN
bit 1 RX_VALID, bit 0 TX_BUSY
0x30 / 0x31
TIMER_COUNT / TIMER_CTRL
IN / OUT
free-running timer
0x40
SLOW_ECHO
IN/OUT
test port that makes the CPU wait a few cycles
0x50 / 0x51
UART_ERR / UART_BAUD
IN / IN-OUT
our extension: error flags and baud select
others
unmapped

read 0x00, writes ignored

## 5. Baseline: Definition, Architecture and Waveform
The baseline is the CPU-only reference version of DSD-8: the complete microprocessor, its memories, control FSM, datapath, and generic I/O handshake, without depending on the UART add-on for correctness. It is the known-good foundation against which later integration work and waveforms are judged.
### Baseline Modules

| Baseline Part | Modules |
Instruction side
prog_counter, instr_memory, instr_decoder
Execution side
register_file, alu, flags_reg
Memory and control
data_memory, control_unit, io_bus
Top level
dsd8_cpu — multi-cycle FSM and retirement outputs
In the baseline simulation, a program is loaded into instruction memory, the CPU fetches and executes it cycle by cycle, and the testbench records one retirement line for every completed instruction. Comparing that trace with the golden trace checks the PC sequence, register writes, memory writes, and flags together, rather than checking only the final answer.
The multiply program in the CPU waveform
![CPU waveform](readme-pictures/05-cpu-waveform.png)
The first instructions of the multiply program. Each instruction takes 4 clock cycles (FETCH, DECODE, EXECUTE, WRITEBACK), and a register changes only at the end of its instruction.
Waveform description: The waveform shows the first instructions of the multiply program moving through FETCH, DECODE, EXECUTE, and WRITEBACK. A register changes only at the end of its instruction, which is the visible proof that the multi-cycle baseline commits results in the correct order.
### Baseline Simulation, Instruction by Instruction
The required baseline smoke program is small enough to read completely, which makes it ideal for proving the processor before the UART is involved.
Instruction
Meaning
Architectural result
What it proves
120D
LDI R1, 0D
R1 = 0D
Fetch, decode and immediate writeback
1407
LDI R2, 07
R2 = 07
Second register write and PC advance
8650
XOR R3, R1, R2
R3 = 0A
Register reads, ALU operation and flags
F000
HLT
halted = 1
Clean stop after four retired instructions
Waveform labels to watch clk, reset, retire_valid, retire_pc, retire_ir, retire_rf_we, retire_rf_addr, retire_rf_data, retired, and halted. The memory and I/O retire signals stay quiet in this program because it contains no load, store, IN, or OUT instruction.
User-supplied baseline waveform — tb_dsd8
![Baseline tb_dsd8 EPWave waveform](readme-pictures/06-baseline-tb-dsd8-epwave-waveform.png)
*How to read it: 120D, 1407, 8650, and F000 retire in order at PC 0–3. Register writes show R1=0D, R2=07, and R3=0A; four instructions retire and halted is asserted.*
The recorded multiply example computes 13 × 7, retires 51 instructions in 212 cycles, and leaves 0x5B (91) on the LEDs. That example is useful because it exercises repeated control flow and arithmetic, not just one isolated ALU operation.

## 6. UART Architecture, Timing Diagrams and Testbenches
The UART is a memory-mapped serial peripheral. The CPU does not need special serial instructions: it writes a byte to the UART transmit port, reads a received byte from the receive port, and polls the status port to learn whether transmission is busy or received data is valid.
### UART Overview

| UART Part | Path / Meaning |
CPU side
OUT 0x20 transmit data; IN 0x21 received data; IN 0x22 status
Transmit path
CPU byte → TX register/FSM → start bit → 8 data bits, LSB first → stop bit → TX pin
Receive path
RX pin → start-bit detection → 16× oversampling → shift register → received byte
Status and errors
Status bit 1: RX_VALID; status bit 0: TX_BUSY; 0x50: error flags; 0x51: baud select
![UART architecture diagram](readme-pictures/19-uart-architecture.svg)
Diagram labels: CPU · OUT data / IN data · IN status · TX path · Byte register/FIFO + FSM · Start, data LSB-first, stop · RX path · Oversampling + shift register · Received byte + valid flag · Status / errors · TX busy, RX valid · Baud select, framing error · TX pin · Serial output · RX pin · Serial input · Parallel byte on the CPU side becomes a timed serial frame on the pin side
The frame format is 8N1: one start bit at logic 0, eight data bits sent least-significant bit first, no parity bit, and one stop bit at logic 1. The receiver oversamples the line so it can sample near the centre of each bit instead of relying on the exact edge.
Idle
Start
D0
D1
D2
D3
D4
D5
D6
D7
Stop
Idle
1
0
0
0
0
1
0
0
1
0
1
1
The timing table above is the byte 0x48, the ASCII character H. Although 0x48 is written as binary 01001000, UART sends the least-significant bit first, so the data bits appear on the wire as 0, 0, 0, 1, 0, 0, 1, 0.
Step through the UART frame for H
Idle = 1 — Before transmission, the TX line rests at logic 1.
Start bit = 0 — The falling start bit tells the receiver that a frame is beginning.
D0-D2 = 0, 0, 0 — The first three data bits of 0x48 are sent least-significant bit first.
D3 = 1 — The fourth transmitted data bit is 1.
D4-D5 = 0, 0 — The next two data bits are both 0, so the line stays low.
D6 = 1 — The seventh transmitted data bit is 1.
D7 = 0 — The final data bit is 0.
Stop bit = 1 — The stop bit ends the frame and returns the line to idle.
Interactive controls in README.html: Previous · Next · Reset.
The UART sending 'H'
![UART frame](readme-pictures/07-uart-frame.png)
One serial frame: a start bit (0), eight data bits with the lowest bit first, and a stop bit (1). The bits decode to 0x48, which is 'H', the first character the CPU echoed.
Writing the transmit port while the UART is busy is ignored, so software should check TX_BUSY before sending the next byte. Reading the receive port returns the received byte and clears RX_VALID. The baud-select and error ports are project extensions that make timing faults visible instead of silent.
Two UARTs at the wrong baud rates
![Baud mismatch](readme-pictures/08-baud-mismatch.png)
UART A sends at 9600 baud and UART B listens at 19200. B reports a framing error and receives the wrong byte (0xE6). This is the expected failure, and our error register shows it.
How the UART testbenches work
The UART is tested at two levels. Unit-style tests drive the serial pins and ports directly to check frame order, status bits, baud selection, and error reporting. System tests run programs on the complete CPU, so an OUT instruction must travel through the decoder, control FSM, I/O bus, UART transmitter, serial line, receiver, status logic, and finally an IN instruction.
Transmit check: write a known byte, observe the start bit, eight LSB-first data bits, and stop bit, and confirm that TX_BUSY behaves correctly.
Receive check: drive a known serial frame into RX, wait for RX_VALID, read the byte through the CPU port, and confirm that reading clears the valid flag.
Echo check: the CPU receives characters and transmits them back; the recorded system run echoed Hi! through the real UART path.
Error check: deliberately use mismatched baud rates and confirm that the receiver reports a framing error instead of silently accepting garbage.
Recorded result: 15 of 15 UART system tests passed in the recorded Icarus Verilog run.
## Required Testbench Simulation Suite
The six required testbenches prove the design from the smallest block to the complete CPU-plus-UART system. Run one testbench at a time: place the design on the design side, place exactly one testbench on the testbench side, select Icarus Verilog, enable EPWave, and confirm both the PASS message and the waveform. In EDA Playground, the dump block must name the current testbench, for example $dumpfile("dump.vcd"); $dumpvars(0, tb_uart_cpu);.
### Exact Run Instructions for Every Required Testbench
Common EDA Playground setup: select Verilog with Icarus Verilog 12.0, put the design code on the design side, put only one testbench on the testbench side, tick Open EPWave after run, and press Run. The testbench must contain a dump block naming itself, for example initial begin $dumpfile("dump.vcd"); $dumpvars(0, tb_uart_cpu); end. In VS Code, keep the matching .hex file at the path expected by the testbench; on EDA Playground, embed the same instruction words in instr_memory because the separate hex file is not present.
Testbench
Design side
Testbench side / program
Expected PASS
Signals to open in EPWave
tb_alu
alu.v
tb_alu.v; no hex program
PASS: exhaustive ALU check
opcode, operand_a, operand_b, result, Z/N/C/V flags
tb_modules
Baseline CPU modules
tb_modules.v; embed features.hex words for instruction-memory check
PASS: module checks
PC, decoded fields, register data, flags, data-memory data
tb_dsd8
Baseline CPU design
tb_dsd8.v; embed 120D, 1407, 8650, F000
PASS: DSD-8 smoke test
clk, reset, retire_ir, retire_rf_data, retired, halted
tb_cpu_features
Baseline CPU design
tb_cpu_features.v; embed all features.hex words
PASS: memory, compare/branch, I/O wait, and retirement
retire_ir, memory write/data, flags, io_port, io_ready, io_rd, io_wr
tb_uart
uart.v FIFO UART design
tb_uart.v; no CPU hex program
PASS: UART TX/RX FIFOs, ordering, status, and overflow
bus_port, bus_read_data, rx, tx, FIFO counts, status, overflow
tb_uart_cpu
Complete CPU + UART design
tb_uart_cpu.v; embed 12A6, E3F0, E4F0, E6F1, F000
PASS: CPU UART OUT/IN/status integration
clk, reset, peripheral port/data, uart_rx, uart_tx, retire_count, halted
Success check: do not accept the run from the waveform alone or the log alone. The PASS line proves the self-checks passed; EPWave shows the timing and values that produced that result.
#
Testbench
Level
Main stimulus
Expected result
1
tb_alu
ALU unit
All operand pairs for opcodes 4–B
PASS exhaustive ALU check
2
tb_modules
Module unit
PC, memories, decoder, control, registers and flags
PASS module checks
3
tb_dsd8
Baseline CPU
120D, 1407, 8650, F000
PASS DSD-8 smoke test
4
tb_cpu_features
CPU features
features.hex
PASS memory, compare/branch, I/O wait and retirement
5
tb_uart
UART unit
FIFO ordering, burst, backpressure and overflow
PASS UART TX/RX FIFOs, ordering, status and overflow
6
tb_uart_cpu
Complete system
12A6, E3F0, E4F0, E6F1, F000
PASS CPU UART OUT/IN/status integration
1. tb_alu
Status: PASS
Purpose: prove every ALU operation and flag.
Simulation: ADD, SUB, AND, OR, XOR, SHL, SHR and CMP are each checked over all 65,536 operand pairs, giving 524,288 checks. The ALU is combinational, so the waveform changes with the inputs rather than waiting for a clock edge.
Labels: opcode, operand_a, operand_b, result, zero, negative, carry, overflow.
2. tb_modules
Status: PASS
Purpose: prove the building blocks before trusting the complete CPU.
Simulation: PC reset/increment/load, instruction-memory read, decoder fields for E541, control outputs, register write/read of A5, flags holding 1010, and data-memory write/read of 5A at address 20.
Labels: PC value, decoded opcode/rd/direction/port, register data, flags and memory data.
3. tb_dsd8
Status: PASS
Purpose: prove the baseline CPU with the smallest complete program.
Simulation: 120D loads R1, 1407 loads R2, 8650 XORs them into R3, and F000 halts. Final proof is R1=0D, R2=07, R3=0A, four retirements and halted=1.
Labels: retire PC/IR, register write address/data, retired count and halted.
4. tb_cpu_features
Status: PASS
Purpose: prove the CPU features that the smoke test does not reach.
Simulation: store and reload AB, compare and take the carry branch, wait for I/O, receive 55 from port 40, send AB to port 41, then halt after nine retired instructions.
Labels: memory write/read, flags, branch path, io_rd, io_wr, io_ready and retirement.
5. tb_uart
Status: PASS
Purpose: prove the FIFO UART without the CPU hiding its behaviour.
Simulation: receive 3C, 96, 5A in order; transmit A6, 5B, C3; fill the TX path with a burst until backpressure; then receive 17 bytes so the 16-byte RX FIFO fills and overflow is reported. Status reaches 07 and remains 05 after draining because overflow is sticky.
Labels: bus port/data, RX, TX, TX/RX FIFO counts, status and overflow.
6. tb_uart_cpu
Status: PASS
Purpose: prove the complete processor and UART working together.
Simulation: 12A6 loads R1, E3F0 sends A6, E4F0 waits for and receives 3C into R2, E6F1 reads status 01 into R3, and F000 halts.
Labels: clock, reset, peripheral port/data, UART RX/TX, retire count and halted.
tb_uart_cpu labelled timing simulation
In the recorded EPWave run the clock period is 10,000ps and each UART bit lasts 160,000ps. The important labelled landmarks are:
35,000ps — FETCH 12A6: the decoder prepares LDI R1, A6.
45,000ps — EXECUTE completes: R1 becomes A6.
55,000–75,000ps — FETCH and complete E3F0: A6 enters the UART transmit path through port F0.
85,000–1,685,000ps — UART transmits: start bit, A6 data bits LSB-first, and stop bit while the CPU waits on the following IN instruction.
1,690,000–3,215,000ps — Testbench sends 3C on RX: the receiver samples the frame and places the byte in the RX FIFO.
3,225,000ps — IN completes: R2 becomes 3C.
3,255,000ps — Status read completes: R3 becomes 01.
3,275,000ps — HLT executes: halted becomes 1.
3,285,000ps — Retire count reaches 5: all five instructions completed.
Reading rule: the long quiet-looking region is not a stuck CPU. It is the correct WAIT_IO interval while serial bits move one at a time; the retire count stays at 2 until the received byte is complete.
### User-Supplied EPWave Waveforms
These are the real EPWave captures supplied for the testbench runs. Each waveform is shown separately so its labels and result can be read without mixing one testbench with another.
tb_dsd8 waveform
![tb_dsd8 EPWave waveform](readme-pictures/09-tb-dsd8-epwave-waveform.png)
*What it proves: the smoke program 120D, 1407, 8650, F000 executes in order, XOR produces R3=0A, and the CPU halts after four retired instructions.*
tb_cpu_features waveform
![tb_cpu_features EPWave waveform](readme-pictures/10-tb-cpu-features-epwave-waveform.png)
*What it proves: data-memory store/load, compare flags, the taken branch, I/O waiting, IN/OUT completion, retirement, and halt all work in one feature program.*
tb_uart waveform
![tb_uart EPWave waveform](readme-pictures/11-tb-uart-epwave-waveform.png)
*What it proves: the UART sends A6, receives 3C, and reports the correct status through the testbench ports. This supplied capture is the earlier UART run; a fresh capture is still needed if the FIFO UART is declared final.*
tb_uart_cpu waveform
![tb_uart_cpu EPWave waveform](readme-pictures/12-tb-uart-cpu-epwave-waveform.png)
*What it proves: the complete CPU-plus-UART system sends A6, waits for and receives 3C, reads status 01, and halts with R1=A6, R2=3C, and R3=01.*
Waveforms still to add: tb_alu and tb_modules have PASS testbench cards above, but their user-supplied EPWave captures have not been added yet. They should be inserted here after those runs so this gallery contains one real waveform for every required testbench.
Simulation idea: a UART test is successful only when the byte, bit order, bit timing, status flags, and CPU-visible result all agree. Checking only the final character would miss timing and handshake faults.
## Commercial Comparison: DSD-8 UART vs 16550 UART
The best commercial comparison is the 16550 UART, represented by devices such as the PC16550D and Texas Instruments TL16C550 family. It is not a complete microprocessor by itself; it is a commercial UART chip designed to sit beside a microprocessor. The processor writes and reads its registers through a parallel bus, while the 16550 converts those bytes to and from a serial line.
![Commercial 16550 UART architecture diagram](readme-pictures/20-commercial-16550-architecture.svg)
Diagram labels: Microprocessor · Parallel data bus · Address + read/write · Register interface · THR / RBR data · IER / IIR interrupts · LCR format, FCR FIFO · LSR status, MCR/MSR modem · TX FIFO · 16 bytes · TX shift register · Parallel → serial · RX FIFO · 16 bytes + error bits · RX shift register · Serial → parallel · Baud generator · Programmable divisor · Interrupt + modem · IRQ, RTS/CTS, DTR/DSR · SOUT · SIN · 16550 architecture: CPU registers → FIFOs → shift registers → serial pins, with baud, interrupt and modem control
How to understand the architecture: for transmission, the microprocessor writes bytes into the transmit holding/FIFO path; the TX shift register adds start, data, optional parity and stop bits and drives SOUT. For reception, SIN enters the RX shift register; completed bytes and their error status enter the RX FIFO, where the processor can read them later. The baud generator creates the internal 16× timing clock, while interrupt and modem-control logic tells the processor and the other device when data or space is available.
Feature
Our DSD-8 UART
Commercial 16550 UART
Difference that matters
Purpose
Educational UART integrated with our own 8-bit CPU
Commercial UART chip for use beside many microprocessors
DSD-8 proves the concept; 16550 is a general product interface
CPU interface
Simple IN/OUT ports in the required testbench version: F0 data and F1 status
Full register map: data, interrupt, FIFO, line-control, modem-control and status registers
16550 is far more configurable by software
Buffering
Latest FIFO version has 16-byte TX and RX FIFOs with sticky RX-overflow status
16-byte TX and RX FIFOs, with receiver error bits stored beside bytes
Buffer depth is now comparable; error tracking is richer in 16550
Baud rate
Designed around 115200 baud at 50 MHz, 434 clocks/bit in the hardware timing
Programmable baud generator; TL16C550 versions support up to about 1–1.5 Mbaud depending on clock/version
16550 adapts to many systems without redesigning RTL
Frame format
Fixed 8N1: 8 data bits, no parity, 1 stop bit
5–8 data bits, even/odd/no parity, 1, 1.5 or 2 stop bits
16550 supports legacy serial equipment and different protocols
Error reporting
RX overflow is reported in the FIFO testbench version
Parity, framing, overrun and break detection/reporting
16550 gives software much better fault diagnosis
CPU notification
CPU polls status or waits in WAIT_IO
Prioritised interrupts for receive, transmit, line status and modem status
16550 lets the CPU do other work instead of waiting
Flow control
No RTS/CTS hardware flow control in the required testbench version
Modem signals and auto-RTS/auto-CTS in TL16C550 versions
16550 can pause a sender before its RX FIFO overflows
Diagnostics
Testbenches and EPWave waveforms prove behaviour externally
Built-in loopback and error-simulation diagnostics
16550 can help isolate faults inside a finished product
Complexity
Small, readable Verilog suitable for learning and viva explanation
Large commercial register/FIFO/interrupt/modem design
Our design is easier to understand; theirs is easier to deploy widely
Conclusion: the difference is mainly scope, not correctness. Both designs use the same UART idea—idle high, start bit, LSB-first data and stop bit—but the 16550 adds programmable timing and format, richer errors, interrupts, modem/flow control and diagnostics for commercial systems. DSD-8 keeps the architecture small enough to design, simulate, waveform-check and explain module by module.
Commercial reference: Texas Instruments TL16C550C product and datasheet page.

## 7. Project Specification and Feature Summary
DSD-8 is a small 8-bit processor described in Verilog. Instructions and data live in separate memories (a Harvard design). Every instruction is 16 bits long and there are 16 of them. The instruction set and the module names are fixed by the course specification. Our task was to build a processor that matches it exactly and to prove that it does.
The proof works like this: the same program runs on our Verilog design and on the supplied reference simulator (tools/dsd8sim.py). Both write one line per finished instruction, and the two files must be identical.
We also added a working UART (serial port), so the processor can send and receive characters.
Feature
Value
Data width
8 bits
Registers
8 general-purpose, R0 to R7 (R0 is an ordinary register)
Flags
Z (zero), N (negative), C (carry, 1 = no borrow), V (signed overflow)
Program counter
9 bits
Instruction memory
512 words of 16 bits, read-only, loaded from program.hex
Data memory
256 bytes
I/O
256 ports, reached with IN and OUT, with an io_ready wait handshake
Instructions
16 opcodes in 5 formats; MOV and NOT are assembler shortcuts
Microarchitecture
Multi-cycle state machine: FETCH, DECODE, EXECUTE, MEM/IO, WRITEBACK, HALTED
Speed in cycles
4 cycles per instruction; LD 5; IN/OUT 4 plus wait cycles
UART
8N1 frame, 16x oversampling, 8 baud rates from 1200 to 115200
Board outputs
8 LEDs and a 2-digit seven-segment display on dsd8_top; the UART TX/RX pins are on the wrapper dsd8_uart_top

## 8. Folder Structure

```text
rtl/                  17 Verilog design files for the processor and UART
tb/                   19 testbenches; tb_dsd8.v is the conformance harness
tb/wave/              2 testbenches that write VCD waveform files
sim/peripherals.v     Reference peripherals for the conformance harness
tools/dsd8asm.py      Assembler: .asm -> .hex
tools/dsd8sim.py      Golden simulator: .hex -> gold.trace
tests/conformance/    2 sample programs from the specification
tests/extended/       40 extended conformance programs (T01-T40)
examples/             15 example programs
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

## 9. Tools Used
<img src="https://brandlogos.sgp1.digitaloceanspaces.com/svg/logos/visual-studio-code.svg" alt="Visual Studio Code official logo" width="140">
Visual Studio Code
Writing, organizing and reviewing the Verilog, testbenches and project files.
![EDA Playground official logo](readme-pictures/14-eda-playground-official-logo.png)
EDA Playground
Running the design and testbenches in the browser and opening EPWave waveforms.
<img src="https://upload.wikimedia.org/wikipedia/en/c/cb/Icarus_Verilog_logo2.png" alt="Icarus Verilog logo" width="140">
Icarus Verilog 12.0
Compiling and simulating the Verilog design and self-checking testbenches.
Tools used for DSD-8: VS Code for development, EDA Playground for browser simulation and EPWave, and Icarus Verilog as the simulator.
| Tool | Needed For | Installation |
|---|---|---|
| Python 3.8+ | Assembler, golden model, test runners | [python.org](https://www.python.org/downloads/) |
| Icarus Verilog 12.0 | Compiling and simulating Verilog | [Icarus installer](https://bleyer.org/icarus/) |
| GTKWave | Viewing waveforms | Included with the Windows Icarus installer |
| Verilator | Optional lint checks | Ubuntu: `sudo apt install verilator` |
| Node.js 18+ | Optional DSD-8 Lab web app | [nodejs.org](https://nodejs.org/) |

Check that the tools are available:

```powershell
python --version
iverilog -V
vvp -V
gtkwave --version
```

## 10. Quick Start: Run Every Test with One Command

From the project root:

```powershell
# Windows
scripts\test.ps1
```

```bash
# Linux / macOS
bash scripts/test.sh
```

This runs all unit testbenches and all 42 conformance programs. It prints `ALL PASSED`, or `SOME TESTS FAILED`, and exits with code `1`. This is the project's CI script (spec section 9.3, item 1).

## 11. Step by Step
### 10.1 Assemble a Program

```powershell
python tools/dsd8asm.py examples/08_loop.asm -o program.hex --listing program.lst
```
program.hex holds one 16-bit word per line. program.lst shows each address, word and source line.
### 10.2 Make the Reference Trace (Golden Model)

```powershell
python tools/dsd8sim.py program.hex --trace gold.trace
```
### 10.3 Simulate the Verilog Design and Write `dut.trace`

The harness reads `program.hex` from the current folder and writes `dut.trace`.

```powershell
iverilog -g2005 -o sim.vvp rtl/dsd8_cpu.v rtl/prog_counter.v rtl/instr_memory.v rtl/instr_decoder.v rtl/register_file.v rtl/alu.v rtl/flags_reg.v rtl/data_memory.v rtl/control_unit.v rtl/io_bus.v sim/peripherals.v tb/tb_dsd8.v
vvp -n sim.vvp
```
### 10.4 Compare the Two Traces

```powershell
# Windows
fc dut.trace gold.trace
```

```bash
# Linux / macOS
diff dut.trace gold.trace && echo IDENTICAL
```
No differences means the processor did exactly what the reference did. For the multiply program, both files have 51 lines and the last one is 0051 00b f000 0 0 00 0 00 00 1010.
Each trace line has ten fields: sequence pc instruction rf_we rf_addr rf_data mem_we mem_addr mem_data flags(ZNCV).
### 10.5 Unit Tests (One Testbench per Module)

```powershell
python scripts/run_unit_tests.py
```
Every testbench prints TESTBENCH: PASS or TESTBENCH: FAIL. Expected result: 18 of 18 pass.
### 10.6 The 10,000-Pair Random ALU Test

It is part of the unit tests. To run it on its own:

```powershell
iverilog -g2005 -o alu.vvp rtl/alu.v tb/tb_alu.v
vvp -n alu.vvp
```
It checks 10,000 random operand pairs for each of the 8 ALU operations (80,000 in total) plus 200 corner pairs against an independent reference. It then prints how often the corner values 0x00, 0x01, 0x7F, 0x80 and 0xFF appeared on each input.
### 10.7 Conformance Suite

```powershell
python scripts/run_conformance_fixed.py --suite all        # 2 samples + T01-T40
python scripts/run_conformance_fixed.py --suite official   # only tests/conformance/
python scripts/run_conformance_fixed.py --suite extended   # only our T01-T40
```
Use run_conformance_fixed.py, not the supplied run_conformance.py (see Troubleshooting). When the official T01-T40 files are handed out, copy them into tests/conformance/ and run --suite official.
Tools used for this project: VS Code for editing and EDA Playground with Icarus Verilog for simulation and EPWave waveforms.
### 10.8 Look at Waveforms

```powershell
iverilog -g2005 -o cpu.vvp rtl/alu.v rtl/control_unit.v rtl/data_memory.v rtl/dsd8_cpu.v rtl/flags_reg.v rtl/instr_decoder.v rtl/instr_memory.v rtl/io_bus.v rtl/prog_counter.v rtl/register_file.v sim/peripherals.v tb/wave/tb_cpu_wave.v
vvp -n cpu.vvp +maxcycles=20000
gtkwave wave.vcd
```
Recorded waveforms are already in the project: gtkwave results/examples/08_loop/wave.vcd results/examples/08_loop/wave.gtkw.
### 10.9 UART Tests

```powershell
iverilog -g2005 -o uart.vvp rtl/*.v tb/tb_uart_system.v
vvp -n uart.vvp
```
Expected result: 15 of 15 UART system tests pass.
### 10.10 Lint

```powershell
verilator --lint-only -Wall --top-module dsd8_top rtl/*.v
```

## 12. Results (Recorded Icarus Verilog 12.0 Run, 2026-12-01)

| Check | Result |
|---|---|
| Verilator lint (`-Wall`) | Clean |
| Unit testbenches | 18 / 18 PASS |
| Random ALU test | 80,000 random + 200 corner pairs, 0 errors |
| Conformance suite | 42 / 42 traces identical |
| UART system tests | 15 / 15 PASS |
| Multiply 13 x 7 | 51 instructions, 212 cycles, LEDs = `0x5B` (`91`) |
| UART echo | CPU echoed `"Hi!"` through the UART |

### Known Limitations

- The official T01-T40 tests were not available, so the local T01-T40 suite is our own implementation.
- The final report PC blocks Icarus Verilog; the recorded numbers come from `results/logs/`. The assembler and golden model were rerun on 2026-12-06 with the same results.
- No FPGA synthesis or board test has been performed.

## 13. Pictures

### Verification Summary

![Verification summary](readme-pictures/16-verification-summary.png)

All test counts from the recorded logs are shown in one chart.

### DSD-8 Lab Web App (Optional)

![Integrated CPU and UART page](readme-pictures/17-integrated-cpu-and-uart-page.png)

The web app replays the recorded simulations cycle by cycle. Here, the CPU reads the UART status while `H` is being sent.

```powershell
scripts\setup.ps1
scripts\run.ps1
```

Then open `http://127.0.0.1:5178`.

## 14. Troubleshooting

| Problem | Cause and Fix |
|---|---|
| Every DUT trace line is `NOP` | Use `run_conformance_fixed.py`; the supplied runner cannot set the nested `imem.IMAGE` parameter under Icarus. |
| `iverilog` is not recognized | Icarus is missing from `PATH`; add `C:\iverilog\bin` or reinstall it with PATH setup. |
| Windows blocks `iverilog.exe` | Device Guard or application control is blocking it. Use another PC or the recorded results in `results/`. |
| `$readmemh` cannot open `program.hex` | Run `vvp` from the folder containing `program.hex`. |
| `python` opens the Microsoft Store | Install Python from python.org and disable the Microsoft Store app execution alias. |
| Trace lines are shifted | `retire_*` is sampled one cycle early or late; retirement must pulse after state update. |
| Flags lag one instruction | The trace reads flags before the flag register updates. |
| BCS/BCC branch incorrectly | DSD-8 uses C=1 for no borrow. |
| CMP corrupts a register | CMP must not assert `rf_we`; it only updates flags. |
| ST writes the wrong value | The address comes from `rs1`; the stored value comes from the source register field. |
| Everything fails from T34 | The `io_ready` handshake is not being honored. |
| Data-memory reads return `x` | Clear data memory at reset/startup. |
| First instruction runs twice or is skipped | Check PC updates during reset release. |
| Signed comparison fails near `0x80` | Use `N != V` for signed less-than. |
| SHR `0x80` gives `0xC0` | SHR must shift in zero, not use arithmetic sign extension. |
| It simulates but will not synthesize | Give every combinational output a default value to avoid inferred latches. |
| UART receives garbage | Both UARTs must use the same baud rate and matching `CLK_FREQ_HZ`. |

## 15. Credits

- **Specification, assembler, golden simulator, harness, and sample programs:** Dr Asim Samejo, Digital System Design course.
- **Design, verification, and documentation:** Israr Ali, Amir Qurban, and Usama bin Adam (TeamIsrar), Sukkur IBA University.
- **Open-source tools:** Icarus Verilog, Verilator, GTKWave, Python, Node.js, and React.

Full details are available in `project_final_report.html`, including design decisions, verification, demonstrations, defence questions, specification deviations, and source listings.
