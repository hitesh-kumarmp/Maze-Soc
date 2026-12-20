# RV32I Autonomous Maze SoC

A standalone FPGA-based System-on-Chip featuring a custom five-stage RISC-V
processor, a parallel hardware BFS accelerator, procedural maze generation,
autonomous navigation and real-time HDMI visualization.

Developed independently for **Zed Rush 2026 — Problem Statement 5**.

![FPGA](https://img.shields.io/badge/FPGA-Zynq--7020-blue)
![ISA](https://img.shields.io/badge/ISA-RV32I-blue)
![Clock](https://img.shields.io/badge/Clock-100MHz-green)
![Timing](https://img.shields.io/badge/Timing-Passed-green)
![HDL](https://img.shields.io/badge/HDL-Verilog-orange)
![Display](https://img.shields.io/badge/Display-HDMI-purple)
![Navigation](https://img.shields.io/badge/Navigation-Autonomous-green)

## 1. Project Overview

The system integrates a custom pipelined RV32I processor with a dedicated
hardware pathfinding accelerator on the Zynq-7020 FPGA.

The processor executes bare-metal firmware responsible for randomized maze
generation, difficulty optimization, peripheral management, collision
detection and gameplay.

The hardware BFS accelerator computes shortest paths using parallel
1024-bit wavefront expansion, enabling both interactive path assistance and
fully autonomous maze navigation.

All gameplay computation takes place in programmable logic without relying
on the ARM Cortex-A9 processing system.

## 2. Repository Structure

```text
.
├── Constraints/
│   └── FPGA pin assignments and timing constraints
├── Python and Hex/
│   ├── Python firmware generator
│   └── Generated firmware memory initialization files
├── RTL/
│   └── Verilog hardware modules
├── Reports/
│   ├── Screenshot 2026-12-20 083819.png
│   ├── Screenshot 2026-12-20 083849.png
│   ├── Screenshot 2026-12-20 083939.png
│   └── Screenshot 2026-12-20 084702.png
├── TB/
│   └── Verilog simulation testbenches
└── README.md
```

## 3. Key Features

- Custom five-stage in-order RV32I processor
- Data forwarding and pipeline hazard detection
- Load-use interlocks and control-hazard flushing
- Memory-mapped peripheral communication
- Procedural 32 × 32 maze generation
- Randomized DFS maze construction
- Hardware-assisted tree diameter optimization
- 12 difficulty-optimized maze candidates
- 1024-bit parallel BFS accelerator
- Real-time shortest-path hints
- Autonomous maze-solving mode
- Dual-port tile RAM
- HDMI output using the ADV7511 transmitter
- Hardware performance counters
- Successful timing closure at 100 MHz

## 4. System Architecture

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
    ADV --> MON[HDMI Display]
```

### Hardware Specifications

| Parameter | Specification |
|---|---|
| Development board | ZedBoard |
| FPGA | XC7Z020-CLG484-1 |
| Processor architecture | RV32I |
| Pipeline depth | Five stages |
| Execution architecture | Scalar, in-order |
| System clock | 100 MHz |
| Register file | 32 × 32-bit |
| Instruction memory | 16 KiB |
| Data memory | 16 KiB |
| Maze dimensions | 32 × 32 |
| Tile capacity | 1024 |
| Tile width | 8 bits |
| Tile memory | 1 KiB |
| BFS bitmap width | 1024 bits |
| Display resolution | 640 × 480 |
| Nominal pixel clock | 25 MHz |
| Calculated display refresh rate | 59.52 Hz |
| HDL | Verilog |
| Development environment | Vivado 2026.1 |

## 5. Five-Stage RV32I Processor

```mermaid
flowchart LR
    IF[Instruction Fetch] --> ID[Instruction Decode]
    ID --> EX[Execute]
    EX --> MEM[Memory Access]
    MEM --> WB[Write Back]
    MEM -. Forwarding .-> EX
    WB -. Forwarding .-> EX
```

The processor implements five pipeline stages with dedicated hazard
management and forwarding logic.

| Pipeline Stage | Responsibility |
|---|---|
| IF | Program counter management and instruction fetch |
| ID | Instruction decoding and register access |
| EX | ALU operations and branch evaluation |
| MEM | Memory and peripheral access |
| WB | Register write-back |

### Supported Instruction Classes

| Class | Instructions |
|---|---|
| Register ALU | ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND |
| Immediate ALU | ADDI, SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI |
| Load | LW, LH, LHU, LB, LBU |
| Store | SW, SH, SB |
| Branch | BEQ, BNE, BLT, BGE, BLTU, BGEU |
| Jump | JAL, JALR |
| Upper Immediate | LUI, AUIPC |

Full architectural compliance certification has not been performed.

## 6. Parallel Hardware BFS Accelerator

The accelerator implements breadth-first search using bit-parallel
wavefront expansion rather than conventional queue-based vertex traversal.

Three 1024-bit registers represent the complete maze state.

| Bitmap | Width |
|---|---:|
| Walls | 1024 bits |
| Visited | 1024 bits |
| Frontier | 1024 bits |

The four neighboring wavefronts are generated using directional shifts:

```text
North = Frontier >> 32
South = Frontier << 32
East  = (Frontier & NOT_RIGHT) << 1
West  = (Frontier & NOT_LEFT) >> 1
```

The next frontier is computed as:

```text
Next_Frontier =
    (North | South | East | West)
    & ~Walls
    & ~Visited
```

Boundary masks prevent horizontal wrapping between maze rows.

Each wavefront expansion processes the complete 1024-bit maze
representation in parallel.

The accelerator provides:

- Destination reachability
- Minimum path distance
- Optimal next tile
- BFS execution cycles

Reverse BFS begins at the destination and expands until the player's
position is reached or no further expansion is possible.

## 7. Dynamic Maze Generation

Maze generation is performed entirely by firmware executing on the
custom RISC-V processor.

The generation algorithm combines randomized depth-first search
with hardware-assisted diameter optimization.

### Generation Pipeline

```mermaid
flowchart TD
    A[Initialize Wall Map] --> B[Seed Xorshift32 PRNG]
    B --> C[Randomized DFS]
    C --> D[Construct BFS Wall Bitmap]
    D --> E[First Farthest-Node Search]
    E --> F[Second Farthest-Node Search]
    F --> G[Evaluate Maze Diameter]
    G --> H{More Candidates?}
    H -->|Yes| C
    H -->|No| I[Restore Hardest Maze]
    I --> J[Initialize Gameplay]
```

### Difficulty Optimization

Hard mode generates 12 candidate mazes and evaluates the diameter
of each candidate.

Each maze contains 225 logical DFS cells.

The hardware accelerator performs:

```text
225 logical cells
× 2 farthest-node searches
× 12 candidates
= 5,400 BFS queries
```

The candidate with the greatest diameter is selected for gameplay,
increasing the minimum required traversal distance.

Easy mode introduces randomized additional passages.

## 8. Autonomous Navigation

The V5.1 firmware supports autonomous navigation using the hardware BFS
accelerator.

```mermaid
flowchart TD
    A[Current Player Position] --> B[Launch Hardware BFS]
    B --> C[Wait for Accelerator]
    C --> D{Reachable?}
    D -->|No| E[Stop]
    D -->|Yes| F[Read Optimal Next Tile]
    F --> G[Update Player Position]
    G --> H{Goal Reached?}
    H -->|No| A
    H -->|Yes| I[Maze Solved]
```

The processor repeatedly requests the optimal next tile from the
accelerator and updates the player position accordingly.

A firmware-controlled delay enables visible autonomous navigation on
the HDMI monitor.

Autonomous navigation has been successfully demonstrated on the
physical ZedBoard.

## 9. Memory-Mapped I/O

| Base Address | Peripheral |
|---|---|
| `0x10000000` | Data memory |
| `0x40000000` | GPIO and performance counters |
| `0x40001000` | Tile RAM |
| `0x40002000` | Hardware BFS accelerator |

### BFS Register Map

| Offset | Register |
|---|---|
| `0x00` | Start command |
| `0x04` | Source tile |
| `0x08` | Destination tile |
| `0x0C` | Busy, done and reachable flags |
| `0x10` | Shortest-path distance |
| `0x14` | Optimal next tile |
| `0x18` | Execution cycle count |
| `0x80–0xFC` | Wall bitmap registers |

## 10. HDMI Display Architecture

```mermaid
flowchart LR
    CPU[RV32I Processor] --> RAM[Dual-Port Tile RAM]
    RAM --> RC[Raster Controller]
    RC --> ADV[ADV7511]
    I2C[I2C Initialization] --> ADV
    ADV --> MON[HDMI Monitor]
```

The display architecture operates independently of processor execution.

The CPU writes tile information into dual-port RAM while the raster
controller continuously reads the tile memory to generate video output.

The ADV7511 transmitter is configured using an I2C initialization
controller and converts the incoming digital video signals into HDMI.

### Memory-Efficient Rendering

A conventional 640 × 480 RGB565 framebuffer requires 600 KiB.

The implemented tile-based display requires only 1 KiB of tile memory,
excluding rendering logic.

| Rendering Architecture | Pixel or Tile Storage |
|---|---:|
| RGB565 framebuffer | 600 KiB |
| Tile-based display | 1 KiB |
| Storage reduction | 600× |

## 11. FPGA Implementation Results

### Timing Analysis

| Timing Parameter | Result |
|---|---:|
| Target frequency | 100 MHz |
| Clock period | 10 ns |
| Worst Negative Slack | +0.133 ns |
| Total Negative Slack | 0.000 ns |
| Worst Hold Slack | +0.106 ns |
| Total Hold Slack | 0.000 ns |
| Worst Pulse Width Slack | +4.500 ns |
| Failing setup endpoints | 0 |
| Failing hold endpoints | 0 |
| Total setup endpoints | 15,179 |
| Timing status | PASS |

The design achieved successful timing closure at 100 MHz.

Iterative architectural optimization improved setup slack from
−5.517 ns to +0.133 ns, a total improvement of 5.650 ns.

![Vivado Timing Summary](Reports/Screenshot%202026-12-20%20083819.png)

### Resource Utilization

| Resource | Used | Available | Utilization |
|---|---:|---:|---:|
| Slice LUTs | 7,534 | 53,200 | 14.16% |
| Slice registers | 5,122 | 106,400 | 4.81% |
| Slices | 2,634 | 13,300 | 19.80% |
| Block RAM tiles | 8.5 | 140 | 6.07% |
| Bonded IOB | 44 | 200 | 22.00% |
| BUFGCTRL | 1 | 32 | 3.13% |

### Hierarchical Resource Breakdown

| Module | LUTs | Registers | BRAM |
|---|---:|---:|---:|
| BFS accelerator | 4,412 | 3,231 | 0 |
| RV32I processor | 2,905 | 1,570 | 4 |
| HDMI controller | 54 | 47 | 0 |
| ADV7511 initializer | 75 | 72 | 0 |
| MMIO controller | 81 | 159 | 4.5 |
| Complete SoC | 7,534 | 5,122 | 8.5 |

![Vivado Resource Utilization](Reports/Screenshot%202026-12-20%20083849.png)

## 12. Power Analysis

| Parameter | Estimated Value |
|---|---:|
| Total on-chip power | 147 mW |
| Static power | 107 mW |
| Dynamic power | 40 mW |
| Clock power | 15 mW |
| Signal power | 4 mW |
| Logic power | 3 mW |
| I/O power | 18 mW |
| BRAM power | <1 mW |
| Junction temperature | 26.7°C |
| Ambient temperature | 25.0°C |
| Analysis confidence | Low |

![Vivado Power Analysis](Reports/Screenshot%202026-12-20%20083939.png)

These figures are Vivado estimates derived from the implemented
netlist. They are not external physical power measurements.

## 13. Hardware BFS Benchmarks

The hardware accelerator was validated using three deterministic maze
configurations in Vivado XSim.

| Test Case | Reachable | Shortest Path | Cycles | Latency |
|---|---|---:|---:|---:|
| Open maze | Yes | 56 | 56 | 560 ns |
| Serpentine corridor | Yes | 448 | 448 | 4,480 ns |
| Unreachable destination | No | N/A | 42 | 420 ns |

**Verification result: 3/3 test cases passed.**

![Hardware BFS Benchmark](Reports/Screenshot%202026-12-20%20084702.png)

At 100 MHz:

```text
Clock period = 10 ns

BFS latency = Execution cycles × 10 ns
```

The accelerator successfully computed a 448-move shortest path
in 4.48 µs in RTL simulation.

The reported latency excludes processor polling and MMIO configuration
overhead.

A measured comparison against ARM Cortex-A9 software BFS remains
future work.

## 14. Hardware Controls

| Control | Function |
|---|---|
| BTNU | Move up |
| BTND | Move down |
| BTNL | Move left |
| BTNR | Move right |
| BTNC | Regenerate maze |
| SW0 | Shortest-path hint |
| SW1 | Difficulty |
| SW6 | Autonomous navigation |
| SW7 | System reset |

### Diagnostic LED Patterns

| Pattern | Description |
|---|---|
| `0xC6` | Hard mode ready |
| `0x36` | Easy mode ready |
| `0xA6` | Autonomous navigation active |
| `0xE6` | Autonomous BFS error |
| `0xFF` | Maze solved |

## 15. Build and Deployment

### Requirements

- AMD Xilinx Vivado
- ZedBoard development board
- Python 3
- HDMI-compatible monitor
- USB-JTAG connection

### Build Procedure

1. Create a new Vivado project targeting `xc7z020clg484-1`.
2. Import the Verilog modules from `RTL/`.
3. Import the XDC files from `Constraints/`.
4. Set `maze_soc` as the synthesis top.
5. Run the Python firmware generator in `Python and Hex/`.
6. Configure the instruction BRAM initialization path to the generated
   `maze_firmware.hex`.
7. Run synthesis and implementation.
8. Generate the bitstream.
9. Program the ZedBoard through Hardware Manager.
10. Connect an HDMI display.

### Simulation

Import the testbenches from `TB/` into Vivado Simulation Sources.

Select the required testbench as the simulation top and launch
behavioral simulation.

## 16. Future Work

- Parallel multi-agent autonomous navigation
- Global direction-field generation using a single reverse BFS
- Real-time dynamic obstacle avoidance
- Further LUT and timing optimization
- Measured Cortex-A9 software versus hardware benchmarking
- Live CPI, MIPS and stall reporting
- Larger dynamically generated environments
- Advanced processor microarchitectural optimizations

## 17. Author

**Hitesh Kumar M.P.**

B.Tech Electronics and Communication Engineering  
Amrita Vishwa Vidyapeetham, Chennai

Independently developed for Zed Rush 2026.
