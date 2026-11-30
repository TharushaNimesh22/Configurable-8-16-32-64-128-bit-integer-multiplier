# Configurable Integer Multiplier: Implementation Results

## Test setup

| Item | Value |
|---|---|
| Board / device | DE0-Nano, Cyclone IV E **EP4CE22F17C6** |
| Tool | Quartus Prime Lite Edition 22.1std.0 Build 915 |
| Top-level entity | `int_mult_top` (parameters `WIDTH`, `ARCH`) |
| Clock constraint | `create_clock -period 5.000` (200 MHz target) in `mult.sdc` |
| Timing model | Slow 1200mV 85C (worst case) |
| Simulator | Modelsim, testbench `tb_int_mult.v` |

---

## Architecture 1: Sequential Shift-and-Add Multiplier (radix-2)

`ARCH = 0` · file `mult_shift_add_seq.v`

One `WIDTH`-bit adder is reused once per clock cycle. Each cycle, if the current multiplier bit `lo[0]` is 1, the multiplicand is added to the upper half of the product, and the whole `{hi, lo}` register shifts right by one.

### 8-bit multiplication (`WIDTH = 8`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 36 | 22,320 | < 1 % |
| Total registers | 30 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 32 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers | Memory bits | DSP elements |
|---|---|---|---|---|
| `int_mult_top` | 36 (1) | 30 (0) | 0 | 0 |
| └ `mult_shift_add_seq:g_seq.g_sa.u_core` | 35 (35) | 30 (30) | 0 | 0 |

**Register count check.** The code has 31 register bits: `hi` (9) + `lo` (8) + `a_r` (8) + `cnt` (4) + `busy` (1) + `done` (1). The top bit of `hi` is always written as 0, so Quartus removed it, leaving **30**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **348.55 MHz** |
| Restricted Fmax | 250.0 MHz (limited by the clock pin's maximum I/O toggle rate) |
| Critical path delay (clock period at Fmax) | 2.869 ns |
| Setup slack at the 5 ns target | +2.131 ns |
| Latency | 9 cycles |
| **Latency (ns)** | **9 × 2.869 = 25.8 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_shift_add_seq:g_seq.g_sa.u_core\|lo[0]` |
| To | `mult_shift_add_seq:g_seq.g_sa.u_core\|hi[7]` |
| Data delay | 2.806 ns |
| Clock skew | −0.058 ns |
| Number of logic levels | 2 |

<!-- "To" node was truncated in the Timing Analyzer view; confirm the full name is hi[7]. -->

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 11 | 1.422 ns | 51 % |
| IC (routing) | 10 | 1.185 ns | 42 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 7 % |

The 10 slowest paths all end in `hi[5]`, `hi[6]` or `hi[7]`. Nine of them start at `lo[0]`, and one starts at `a_r[0]`.

**Interpretation.** The critical path is the single adder:

```verilog
wire [WIDTH:0] sum = hi + (lo[0] ? {1'b0, a_r} : 0);
hi <= {1'b0, sum[WIDTH:1]};   // hi[7] receives sum[8], the carry-out
```

`lo[0]` selects whether the multiplicand is added and drives all 8 adder bits, so it has a long routing wire. The carry then ripples through the full carry chain to the final carry-out `sum[8]`, which is stored in `hi[7]` because of the right shift. Quartus counts the merged mux and adder as one logic level and the dedicated carry chain as the second, so the path has only 2 logic levels even though it passes through 11 cells.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 9 cycles |
| Simulated time | 5,898,305 ns |

ModelSim transcript:

```
# WIDTH=8 ARCH=0 : 65536 tests, 0 errors, latency=9 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 60 | 22,320 | < 1 % |
| Total registers | 55 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 64 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `hi` (16, top bit removed) + `lo` (16) + `a_r` (16) + `cnt` (5) + `busy` (1) + `done` (1) = **55**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **302.76 MHz** |
| Restricted Fmax | 250.0 MHz (limited by the clock pin's maximum I/O toggle rate) |
| Critical path delay (clock period at Fmax) | 3.303 ns |
| Setup slack at the 5 ns target | +1.697 ns |
| Latency | 17 cycles |
| **Latency (ns)** | **17 × 3.303 = 56.2 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_shift_add_seq:g_seq.g_sa.u_core\|lo[0]` |
| To | `mult_shift_add_seq:g_seq.g_sa.u_core\|hi[15]` |
| Data delay | 3.240 ns |
| Clock skew | −0.058 ns |
| Number of logic levels | 2 |

<!-- "To" node was truncated in the Timing Analyzer view; confirm the full name is hi[15]. -->

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 19 | 1.886 ns | 58 % |
| IC (routing) | 18 | 1.155 ns | 36 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 6 % |

All 10 slowest paths start at `lo[0]` and end in `hi[13]`, `hi[14]` or `hi[15]`.

**Compared with 8-bit.** The path is the same (`lo[0]` → carry chain → top bit of `hi`), but the carry chain is twice as long. Cell delay rose from 1.422 ns to 1.886 ns, about 58 ps per extra bit, while routing delay stayed almost the same (1.185 → 1.155 ns). Fmax fell 13 % (348.55 → 302.76 MHz). Latency in nanoseconds more than doubled (25.8 → 56.2 ns), because the cycle count doubled *and* each cycle got longer.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 17 cycles |
| Simulated time | 342,105 ns |

ModelSim transcript:

```
# WIDTH=16 ARCH=0 : 2012 tests, 0 errors, latency=17 cycles -> PASS
```

### 32-bit multiplication (`WIDTH = 32`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 109 | 22,320 | < 1 % |
| Total registers | 104 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `hi` (32, top bit removed) + `lo` (32) + `a_r` (32) + `cnt` (6) + `busy` (1) + `done` (1) = **104**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **229.1 MHz** |
| Restricted Fmax | 229.1 MHz (below the 250 MHz clock-pin limit, so now limited by the logic itself) |
| Critical path delay (clock period at Fmax) | 4.365 ns |
| Setup slack at the 5 ns target | +0.635 ns |
| Latency | 33 cycles |
| **Latency (ns)** | **33 × 4.365 = 144.0 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_shift_add_seq:g_seq.g_sa.u_core\|lo[0]` |
| To | `mult_shift_add_seq:g_seq.g_sa.u_core\|hi[31]` |
| Data delay | 4.298 ns |
| Clock skew | −0.062 ns |
| Number of logic levels | 2 |

<!-- "To" node was truncated in the Timing Analyzer view; confirm the full name is hi[31]. -->

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 35 | 2.814 ns | 65 % |
| IC (routing) | 34 | 1.285 ns | 30 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 5 % |

All 10 slowest paths start at `lo[0]` and end in `hi[29]`, `hi[30]` or `hi[31]`.

**Compared with 16-bit.** The path is the same, with a carry chain twice as long. Cell delay rose from 1.886 ns to 2.814 ns, again about 58 ps per extra bit, so carry-chain delay is growing linearly with width. Routing grew only slightly (1.155 → 1.285 ns). The share of the path spent in logic keeps rising (51 % → 58 % → 65 %), showing that the carry chain increasingly dominates. Fmax fell 24 % (302.76 → 229.1 MHz) and is now below the 250 MHz clock-pin limit, so Fmax and Restricted Fmax are equal. Latency in nanoseconds rose 2.6× (56.2 → 144.0 ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 33 cycles |
| Simulated time | 664,025 ns |

ModelSim transcript:

```
# WIDTH=32 ARCH=0 : 2012 tests, 0 errors, latency=33 cycles -> PASS
```

### 64-bit multiplication (`WIDTH = 64`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 206 | 22,320 | < 1 % |
| Total registers | 201 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `hi` (64, top bit removed) + `lo` (64) + `a_r` (64) + `cnt` (7) + `busy` (1) + `done` (1) = **201**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **169.81 MHz** |
| Restricted Fmax | 169.81 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 5.889 ns |
| Setup slack at the 5 ns target | −0.889 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 65 cycles |
| **Latency (ns)** | **65 × 5.889 = 382.8 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_shift_add_seq:g_seq.g_sa.u_core\|lo[0]` |
| To | `mult_shift_add_seq:g_seq.g_sa.u_core\|hi[63]` |
| Data delay | 5.818 ns |
| Clock skew | −0.066 ns |
| Number of logic levels | 2 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 67 | 4.670 ns | 80 % |
| IC (routing) | 66 | 0.949 ns | 16 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 3 % |

All 10 slowest paths start at `lo[0]` and end in `hi[61]`, `hi[62]` or `hi[63]`.

**Compared with 32-bit.** The path is the same, with a carry chain twice as long. Cell delay rose from 2.814 ns to 4.670 ns, again about 58 ps per extra bit. Routing delay fell slightly (1.285 → 0.949 ns): routing depends on placement and varies between runs, while carry-chain delay follows a steady linear trend. The carry chain now makes up 80 % of the path. Fmax fell 26 % (229.1 → 169.81 MHz), and latency in nanoseconds rose 2.7× (144.0 → 382.8 ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 65 cycles |
| Simulated time | 1,307,865 ns |

ModelSim transcript:

```
# WIDTH=64 ARCH=0 : 2012 tests, 0 errors, latency=65 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

_Pending._

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 36 | 30 | 0 | 0 | 348.55 | 9 | 25.8 | `lo[0]` → `hi[7]` | _pending_ |
| 16 | | | | | | | | | |
| 32 | | | | | | | | | |
| 64 | | | | | | | | | |
| 128 | | | | | | | | | |
