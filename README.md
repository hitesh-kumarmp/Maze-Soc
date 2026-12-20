# RV32I Autonomous Maze SoC

A standalone FPGA-based maze navigation system built around a custom five-stage
RV32I pipelined processor, a parallel hardware BFS accelerator, procedural maze
generation and real-time HDMI visualization.

Developed independently for **Zed Rush 2026 — Problem Statement 5**.

**Developer:** Hitesh Kumar M.P.  
**Institution:** Amrita Vishwa Vidyapeetham, Chennai  
**Target:** ZedBoard — Xilinx Zynq-7020  
**Tools:** Vivado 2026.1, Verilog HDL, Python

![FPGA](https://img.shields.io/badge/FPGA-Zynq--7020-blue)
![ISA](https://img.shields.io/badge/ISA-RV32I-blue)
![Clock](https://img.shields.io/badge/Clock-100%20MHz-green)
![Timing](https://img.shields.io/badge/Timing-Passed-green)
![HDL](https://img.shields.io/badge/HDL-Verilog-orange)
![Video](https://img.shields.io/badge/Display-HDMI-purple)

## 1. Overview

The project integrates a custom RISC-V processor and a hardware pathfinding
accelerator into a standalone System-on-Chip implemented in the programmable
logic of the Zynq-7020 FPGA.

The processor executes bare-metal firmware responsible for generating mazes,
handling user input, detecting collisions, selecting difficult maze
configurations and controlling the hardware BFS accelerator.

The system supports manual gameplay, shortest-path assistance and fully
autonomous maze navigation.

Game execution does not depend on the ARM Cortex-A9 processing system.

## 2. Key Features

- Custom five-stage, in-order RV32I processor
- Register forwarding and pipeline hazard detection
- Load-use interlocks and control-hazard flushing
- Memory-mapped peripheral interface
- Procedural 32 × 32 maze generation
- Randomized depth-first search (DFS)
- Maze difficulty optimization using tree diameter
- 12 maze candidates in hard mode
- 5,400 hardware BFS queries during hard-mode generation
- 1024-bit parallel BFS accelerator
- Shortest-path hints
- Autonomous hardware-assisted navigation
- Dual-port tile memory
- HDMI visualization using the onboard ADV7511 transmitter
- Hardware performance counters
- Successful 100 MHz timing closure

## 3. System Architecture

```mermaid
flowchart TD
    IM[Instruction BRAM] --> CPU[Five-Stage RV32I Processor]
    HU[Hazard and Forwarding Unit] <--> CPU
    CPU <--> DM[Data BRAM]
    CPU <--> BUS[32-bit Memory-Mapped Bus]
    BUS <--> GPIO[GPIO Controller]
    BUS <--> BFS[1024-bit BFS Accelerator]
    BUS <--> TILE[Dual-Port Tile RAM]
    BUS <--> PERF[Performance Counters]
    BTN[Buttons and Switches] --> GPIO
    GPIO --> LED[LEDs]
    TILE --> HDMI[HDMI Controller]
    HDMI --> ADV[ADV7511 Transmitter]
    ADV --> MON[HDMI Monitor]
```

### Hardware Specifications

| Parameter | Specification |
|---|---|
| FPGA | XC7Z020-CLG484-1 |
| Processor ISA | RV32I integer instruction subset |
| Pipeline | Five-stage |
| Execution | Scalar, in-order |
| Register file | 32 × 32-bit |
| System clock | 100 MHz |
| Instruction memory | 16 KiB |
| Data memory | 16 KiB |
| Maze dimensions | 32 × 32 |
| Maze capacity | 1024 tiles |
| Tile data width | 8 bits |
| Tile memory | 1 KiB |
| BFS bitmap width | 1024 bits |
| Display resolution | 640 × 480 |
| Nominal pixel clock | 25 MHz |
| Calculated refresh rate | 59.52 Hz |

## 4. RISC-V Processor

The processor follows a conventional five-stage pipeline:

```mermaid
flowchart LR
    IF[Instruction Fetch] --> ID[Instruction Decode]
    ID --> EX[Execute]
    EX --> MEM[Memory Access]
    MEM --> WB[Write Back]
    MEM -. Forwarding .-> EX
    WB -. Forwarding .-> EX
```

| Stage | Function |
|---|---|
| IF | Program counter and instruction fetch |
| ID | Instruction decoding and register access |
| EX | Arithmetic, logical operations and branch evaluation |
| MEM | Data memory and peripheral access |
| WB | Architectural register write-back |

### Implemented Instruction Classes

| Class | Instructions |
|---|---|
| Register ALU | ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND |
| Immediate ALU | ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI |
| Load | LW, LH, LHU, LB, LBU |
| Store | SW, SH, SB |
| Branch | BEQ, BNE, BLT, BGE, BLTU, BGEU |
| Jump | JAL, JALR |
| Upper immediate | LUI, AUIPC |

Full architectural compliance certification has not been performed.

## 5. Hardware BFS Accelerator

Unlike conventional queue-based software BFS, the accelerator represents
the maze using three parallel bitmaps:

| Bitmap | Width |
|---|---:|
| Wall map | 1024 bits |
| Visited map | 1024 bits |
| Current frontier | 1024 bits |

The next frontier is generated using directional shifts and Boolean
operations across the entire maze.

```text
North = Frontier >> 32
South = Frontier << 32
East  = (Frontier & NOT_RIGHT) << 1
West  = (Frontier & NOT_LEFT) >> 1

Next_Frontier =
    (North | South | East | West)
    & ~Walls
    & ~Visited
```

Column masks prevent horizontal wrapping between adjacent rows.

The accelerator performs reverse BFS from the destination and returns:

- Destination reachability
- Minimum path distance
- Optimal next tile
- Execution cycle count

For reachable destinations, the tested accelerator completes one
wavefront expansion per clock cycle.

## 6. Dynamic Maze Generation

Maze generation is performed by firmware executing on the custom
RV32I processor.

### Generation Process

1. Initialize the maze with walls.
2. Use the hardware cycle counter to seed a xorshift32 PRNG.
3. Generate connected passages using randomized DFS.
4. Construct the accelerator wall bitmap.
5. Evaluate shortest-path distances using hardware BFS.
6. Find diameter endpoints using two farthest-node searches.
7. Generate 12 candidate mazes in hard mode.
8. Select the candidate with the greatest diameter.
9. Restore the selected maze and initialize gameplay.

Hard mode produces a perfect maze with a unique path between connected
locations. Easy mode introduces additional passages to reduce difficulty.

Each hard-mode maze candidate contains 225 logical DFS cells.

The diameter search performs:

```text
225 cells × 2 searches × 12 candidates = 5,400 BFS queries
```

## 7. Autonomous Navigation

Autonomous navigation allows the system to solve dynamically generated
mazes without manual input.

```mermaid
flowchart TD
    A[Read Current Player Position] --> B[Launch Hardware BFS]
    B --> C[Wait for Completion]
    C --> D{Goal Reachable?}
    D -->|No| E[Stop Navigation]
    D -->|Yes| F[Read Optimal Next Tile]
    F --> G[Update Player Position]
    G --> H{Goal Reached?}
    H -->|No| A
    H -->|Yes| I[Maze Solved]
```

The processor repeatedly requests the optimal next move from the BFS
accelerator and updates the player position in tile memory.

A firmware-controlled delay makes the autonomous movement visible
on the HDMI display.

Autonomous navigation has been successfully demonstrated on the physical
ZedBoard using the V5.1 firmware.

## 8. Memory-Mapped I/O

| Base address | Peripheral |
|---|---|
| `0x10000000` | Data memory |
| `0x40000000` | GPIO and performance counters |
| `0x40001000` | Tile RAM |
| `0x40002000` | BFS accelerator |

### BFS Register Map

| Offset | Register |
|---|---|
| `0x00` | Start command |
| `0x04` | Source tile |
| `0x08` | Destination tile |
| `0x0C` | Busy, done and reachable status |
| `0x10` | Shortest-path distance |
| `0x14` | Optimal next tile |
| `0x18` | Execution cycles |
| `0x80–0xFC` | Wall bitmap registers |

## 9. HDMI Display Architecture

The processor writes tile values to a dual-port tile memory.

An independent hardware raster controller reads the tile memory and
generates pixel colours, synchronization signals and video timing.

The onboard ADV7511 HDMI transmitter receives the video signals and
is configured through an I2C initialization sequence.

```mermaid
flowchart LR
    CPU[RV32I Processor] --> RAM[Tile RAM]
    RAM --> RC[Raster Controller]
    RC --> ADV[ADV7511]
    ADV --> HDMI[HDMI Display]
    I2C[I2C Initialization] --> ADV
```

Instead of storing a complete 640 × 480 RGB565 framebuffer, which
requires 600 KiB, the system stores only 1 KiB of tile codes.

This substantially reduces display memory requirements.

## 10. Implementation Results

### Timing Analysis

| Parameter | Result |
|---|---:|
| Target frequency | 100 MHz |
| Clock period | 10 ns |
| Worst Negative Slack (WNS) | +0.133 ns |
| Total Negative Slack (TNS) | 0.000 ns |
| Worst Hold Slack (WHS) | +0.106 ns |
| Total Hold Slack (THS) | 0.000 ns |
| Worst Pulse Width Slack | +4.500 ns |
| Failing setup endpoints | 0 |
| Failing hold endpoints | 0 |
| Total setup endpoints | 15,179 |
| Timing status | PASS |

Timing optimization improved setup slack from −5.517 ns to +0.133 ns,
an improvement of 5.650 ns.

![Timing Summary](Reports/Screenshot%202026-12-20%20083819%282%29.webp)

### Resource Utilization

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 7,534 | 53,200 | 14.16% |
| Slice registers | 5,122 | 106,400 | 4.81% |
| Slices | 2,634 | 13,300 | 19.80% |
| Block RAM tiles | 8.5 | 140 | 6.07% |
| Bonded IOB | 44 | 200 | 22.00% |
| BUFGCTRL | 1 | 32 | 3.13% |

### Hierarchical Utilization

| Module | LUTs | Registers | BRAM |
|---|---:|---:|---:|
| BFS accelerator | 4,412 | 3,231 | 0 |
| RV32I processor | 2,905 | 1,570 | 4 |
| HDMI controller | 54 | 47 | 0 |
| ADV7511 initializer | 75 | 72 | 0 |
| MMIO controller | 81 | 159 | 4.5 |
| Total SoC | 7,534 | 5,122 | 8.5 |

![Hierarchical Utilization](Reports/Screenshot%202026-12-20%20083849%282%29.webp)

### Power Analysis

| Parameter | Result |
|---|---:|
| Estimated total on-chip power | 147 mW |
| Estimated static power | 107 mW |
| Estimated dynamic power | 40 mW |
| Estimated junction temperature | 26.7°C |
| Ambient temperature | 25.0°C |
| Analysis confidence | Low |

![Power Analysis](Reports/Screenshot%202026-12-20%20083939%282%29.webp)

Power values are Vivado implementation estimates and have not been
independently measured using external instrumentation.

## 11. BFS Accelerator Benchmarks

The hardware BFS accelerator was validated using three deterministic
32 × 32 maze configurations in Vivado XSim.

| Test | Reachable | Shortest Distance | Cycles | Latency |
|---|---|---:|---:|---:|
| Open maze | Yes | 56 | 56 | 0.560 µs |
| Serpentine corridor | Yes | 448 | 448 | 4.480 µs |
| Blocked maze | No | N/A | 42 | 0.420 µs |

**All three test cases matched the expected reachability and distance.**

![BFS Benchmark](Reports/Screenshot%202026-12-20%20084702%281%29.png)

Accelerator latency is calculated using the RTL execution cycle counter
and the 100 MHz clock period:

```text
Latency = BFS execution cycles × 10 ns
```

These results represent accelerator computation latency, excluding
MMIO configuration and processor polling overhead.

A measured Cortex-A9 software speedup comparison remains future work.

## 12. Board Controls

| Control | Function |
|---|---|
| BTNU | Move up |
| BTND | Move down |
| BTNL | Move left |
| BTNR | Move right |
| BTNC | Generate a new maze |
| SW0 | Enable shortest-path hints |
| SW1 | Difficulty selection |
| SW6 | Autonomous navigation |
| SW7 | System reset |

### Display Legend

| Colour | Meaning |
|---|---|
| Dark blue | Traversable passage |
| Grey-blue | Wall |
| Cyan | Player |
| Green | Destination |
| Yellow | Shortest-path hint |

### Diagnostic LED Signatures

| Pattern | Status |
|---|---|
| `0xC6` | Hard mode ready |
| `0x36` | Easy mode ready |
| `0xA6` | Autonomous navigation active |
| `0xE6` | Autonomous pathfinding error |
| `0xFF` | Maze solved |

## 13. Build Instructions

### Requirements

- AMD Xilinx Vivado
- ZedBoard development board
- HDMI monitor
- USB-JTAG cable
- Python 3 for firmware generation

### Procedure

1. Create a Vivado RTL project targeting `xc7z020clg484-1`.
2. Import the Verilog source modules.
3. Add the ZedBoard XDC constraints.
4. Set `maze_soc` as the synthesis top.
5. Execute the Python firmware generator.
6. Configure the instruction BRAM initialization file to point to
   the generated `maze_firmware.hex`.
7. Run synthesis.
8. Run implementation.
9. Generate the bitstream.
10. Program the ZedBoard using Vivado Hardware Manager.
11. Connect the HDMI monitor and release system reset.

Alternatively, use the supplied prebuilt bitstream to demonstrate
the system without rebuilding the RTL.

## 14. Future Work

- Measured hardware versus ARM Cortex-A9 benchmarking
- Live CPI and MIPS analysis
- Global direction-field generation using reverse BFS
- Simultaneous multi-agent autonomous navigation
- Larger maze dimensions
- Further reduction of accelerator LUT utilization
- Dynamic obstacle avoidance and replanning
- Branch prediction and deeper processor pipelines

## 15. Author

**Hitesh Kumar M.P.**  
B.Tech Electronics and Communication Engineering  
Amrita Vishwa Vidyapeetham, Chennai

Developed independently for Zed Rush 2026.
