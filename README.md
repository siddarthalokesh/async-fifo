# Asynchronous FIFO — RTL Design in Verilog

A clean, fully-parametric **Asynchronous First-In First-Out (FIFO)** memory implemented in Verilog, simulated in Xilinx Vivado 2025.2, and targeting the **Kintex-7 xc7k70tfbv676-1** device.

---

## Table of Contents

1. [Overview](#overview)
2. [Specifications](#specifications)
3. [Design Details](#design-details)
4. [Key Concepts](#key-concepts)
5. [File Structure](#file-structure)
6. [How to Simulate](#how-to-simulate)
7. [Waveform Guide](#waveform-guide)
8. [Port Description](#port-description)
9. [Parameters](#parameters)

---

## Overview

### What is an Asynchronous FIFO?

A FIFO (First-In First-Out) is a buffering memory where data is read out in the exact order it was written. An **asynchronous** FIFO has **two independent clock domains**: a write clock (`wr_clk`) controlling data entry, and a read clock (`rd_clk`) controlling data exit. These clocks have no fixed phase or frequency relationship — they are completely independent.

### Why Async FIFO Over Sync FIFO?

A **synchronous FIFO** uses a single shared clock for both ports and is simple to design. However, real systems often contain subsystems that run at different clock frequencies — for example:

| Scenario | Clock A | Clock B |
|---|---|---|
| CPU ↔ DDR interface | 300 MHz | 1600 MHz |
| Ethernet MAC ↔ Application logic | 125 MHz | 200 MHz |
| ADC ↔ DSP pipeline | 80 MHz | 240 MHz |

Directly connecting signals across such a **Clock Domain Crossing (CDC)** without synchronization causes **metastability**: flip-flops can enter an indeterminate output state that can corrupt entire datapaths. An asynchronous FIFO is the standard hardware solution — it decouples the write and read sides, uses **Gray-coded pointer synchronization** to safely cross the clock boundary, and provides reliable `full`/`empty` flags to each clock domain.

---

## Specifications

| Parameter         | Value                              |
|-------------------|------------------------------------|
| Data width        | 8 bits (parametric via `WIDTH`)    |
| FIFO depth        | 8 entries (parametric via `DEPTH`) |
| Pointer width     | 4 bits (`$clog2(8) + 1`)           |
| Write clock       | Independent (`wr_clk`)             |
| Read clock        | Independent (`rd_clk`)             |
| Reset             | Active-high, per-domain (`wr_rst`, `rd_rst`) |
| Read latency      | 1 cycle (registered output from RAM) |
| Full/Empty flags  | Combinational within each domain   |
| CDC method        | Gray code + 2-FF synchronizer      |
| Target device     | Xilinx Kintex-7 xc7k70tfbv676-1   |
| Tool              | Vivado 2025.2                      |

---

## Design Details

The design is split into four Verilog modules, each with a single clear responsibility.

### `dual_port_ram.v` — Shared Memory

The actual data store. A register array `mem[0:DEPTH-1]` with completely **separate write and read ports driven by different clocks**:

- **Write port** (`wr_clk`, `wr_en`, `wr_addr`, `wr_data`): on each rising edge of `wr_clk`, if `wr_en` is asserted, `wr_data` is written to `mem[wr_addr]`.
- **Read port** (`rd_clk`, `rd_addr`, `rd_data`): on each rising edge of `rd_clk`, `mem[rd_addr]` is latched into `rd_data` (registered, 1-cycle latency).

The dual-clock nature of this RAM is what makes the asynchronous separation possible.

---

### `gray_ptr_counter.v` — Gray Code Pointer

A combined binary counter + Gray code encoder, one instance each in the write and read domains:

- **Binary pointer** (`bin_ptr`): increments by 1 each cycle the enable (`en`) is high. Its lower `$clog2(DEPTH)` bits address the RAM; the extra MSB tracks wrap-around.
- **Gray pointer** (`gray_ptr`): combinationally derived from the binary pointer as `gray_ptr = bin_ptr ^ (bin_ptr >> 1)`.

**Why Gray code?** When a binary counter wraps (e.g., `0111 → 1000`), multiple bits flip simultaneously. If this crosses a clock boundary even one bit can be sampled mid-transition, producing a garbage pointer. Gray code guarantees **only one bit changes per count step**, so even if the synchronizer samples at the worst moment it can only see one count off — never a wild pointer value.

---

### `sync_2ff.v` — 2-FF Synchronizer

The standard circuit for safely crossing a slow-changing signal from one clock domain into another:

```
async_in ──► [FF1, dest_clk] ──► [FF2, dest_clk] ──► sync_out
                 (may go metastable)      (resolves)
```

- `FF1` can go metastable when it samples `async_in` near a transition.
- `FF2` is clocked one full destination-clock cycle later, giving `FF1`'s output time to resolve to a valid logic level (MTBF >> simulation window for typical FPGA flip-flops).
- `sync_out` is guaranteed stable and safe to use in the destination domain.

Two instances are used: one brings the **read pointer Gray code into the write domain** (for `full` generation), and one brings the **write pointer Gray code into the read domain** (for `empty` generation).

---

### `async fifo.v` — Top-Level Integration

The structural top-level wires all sub-modules together:

```
 wr_clk domain                        rd_clk domain
 ──────────────                        ──────────────
 gray_ptr_counter (wr)                 gray_ptr_counter (rd)
   ↓ wr_ptr_gray                         ↓ rd_ptr_gray
 sync_2ff → wr_ptr_gray_sync           sync_2ff → rd_ptr_gray_sync
   (into read domain)                     (into write domain)
           ↓                                       ↓
      EMPTY check                           FULL check
   (rd domain)                            (wr domain)

         ──────────────────────────────
                dual_port_ram
            wr_clk ────── rd_clk
         ──────────────────────────────
```

**Full condition** (write domain, using Cummings' formula):

```verilog
full = (wr_ptr_gray == {~rd_ptr_gray_sync[MSB:MSB-1], rd_ptr_gray_sync[MSB-2:0]})
```

The top 2 bits are inverted on the write-pointer side — this detects the one-extra-wrap-around that means full, while Gray code equality alone means empty.

**Empty condition** (read domain):

```verilog
empty = (rd_ptr_gray == wr_ptr_gray_sync)
```

Both pointers pointing to the same Gray code (read has caught up with write) means nothing is left to read.

---

## Key Concepts

| Concept | Summary |
|---|---|
| **Clock Domain Crossing (CDC)** | Signals crossing between `wr_clk` and `rd_clk` must be synchronized or they risk metastability |
| **Metastability** | A flip-flop entering an undefined output state when its setup/hold window is violated; resolved by giving it time to settle |
| **Gray code encoding** | Encoding where adjacent values differ by exactly one bit; limits metastability damage to ±1 count at worst |
| **N+1 bit pointers** | Pointers are 1 bit wider than the address bus; the extra MSB disambiguates FULL from EMPTY when lower address bits are equal |
| **2-FF synchronizer** | Two cascaded flip-flops in the destination domain; FF1 absorbs metastability, FF2 produces a stable, safe value |
| **Brick 6 full formula** | Cummings' technique: compare Gray wr_ptr to Gray rd_ptr with the top 2 bits inverted, in write domain |

---

## File Structure

```
async fifo/
├── .gitignore                              # Excludes all Vivado build artifacts
├── README.md                               # This file
├── async fifo.xpr                          # Vivado project file (open in Vivado)
└── async fifo.srcs/
    ├── sources_1/new/
    │   ├── dual_port_ram.v                 # RTL: dual-clock register array
    │   ├── gray_ptr_counter.v              # RTL: binary counter + Gray encoder
    │   ├── sync_2ff.v                      # RTL: 2-FF clock-domain synchronizer
    │   └── async fifo.v                    # RTL: top-level async FIFO (structural)
    └── sim_1/new/
        └── tb_async_fifo.v                 # Testbench: dual-clock verification
```

---

## How to Simulate

### Vivado GUI

1. Open **Vivado 2025.2**.
2. **File → Open Project** → select `async fifo.xpr`.
3. In the *Flow Navigator*, click **Run Simulation → Run Behavioral Simulation**.
4. In the waveform window, add these signals for a complete view:
   ```
   wr_clk, wr_rst, wr_en, wr_data, full
   rd_clk, rd_rst, rd_en, rd_data, empty
   dut/wr_ptr_bin, dut/wr_ptr_gray
   dut/rd_ptr_bin, dut/rd_ptr_gray
   dut/wr_ptr_gray_sync, dut/rd_ptr_gray_sync
   ```
5. Press **F3** (Run All) to complete the simulation.
6. Check the **Tcl Console** for the pass/fail summary printed by the testbench.

### Vivado Tcl Console

```tcl
# After opening the project:
launch_simulation
run all
```

### Expected Console Output

```
[...]  +++ FIFO no longer empty +++
[...]  READ OK: idx 0, data = a0
[...]  READ OK: idx 1, data = a1
       ...
[...]  READ OK: idx 11, data = ab
[...]  WRITE: all 12 values pushed

===== TEST PASSED: all 12 reads matched expected data =====
```

---

## Waveform Guide

| Phase | What the testbench does | What to observe |
|---|---|---|
| 0–20 ns | Both resets asserted | `empty=1`, `full=0`, all pointers = 0 |
| 20 ns | Resets released | FIFO ready |
| ~21–80 ns | Writes 12 values (0xA0–0xAB) at ~143 MHz | `empty` goes low; `full` pulses as FIFO fills |
| ~60–500 ns | Reads at ~77 MHz, interleaved with writes | `rd_data` matches written order; `empty` re-asserts after last read |
| 500 ns | `$finish` | Pass/fail banner in Tcl console |

---

## Port Description

### `async_fifo` (top-level)

| Port      | Domain     | Dir    | Width   | Description                      |
|-----------|------------|--------|---------|----------------------------------|
| `wr_clk`  | Write      | input  | 1       | Write clock                      |
| `wr_rst`  | Write      | input  | 1       | Active-high write-domain reset   |
| `wr_en`   | Write      | input  | 1       | Write enable                     |
| `wr_data` | Write      | input  | `WIDTH` | Data word to write               |
| `full`    | Write      | output | 1       | FIFO full flag (write domain)    |
| `rd_clk`  | Read       | input  | 1       | Read clock                       |
| `rd_rst`  | Read       | input  | 1       | Active-high read-domain reset    |
| `rd_en`   | Read       | input  | 1       | Read enable                      |
| `rd_data` | Read       | output | `WIDTH` | Data word read out               |
| `empty`   | Read       | output | 1       | FIFO empty flag (read domain)    |

---

## Parameters

| Parameter   | Default | Description                                                 |
|-------------|---------|-------------------------------------------------------------|
| `DEPTH`     | 8       | Number of entries (must be a power of 2)                    |
| `WIDTH`     | 8       | Data bus width in bits                                      |
| `PTR_WIDTH` | 4       | Pointer width = `$clog2(DEPTH) + 1` (do not change independently) |

---

*Design by Siddharth — portfolio project.*
