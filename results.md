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

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 399 | 22,320 | 2 % |
| Total registers | 394 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `hi` (128, top bit removed) + `lo` (128) + `a_r` (128) + `cnt` (8) + `busy` (1) + `done` (1) = **394**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **107.32 MHz** |
| Restricted Fmax | 107.32 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 9.318 ns |
| Setup slack at the 5 ns target | −4.318 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 129 cycles |
| **Latency (ns)** | **129 × 9.318 = 1,202.0 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_shift_add_seq:g_seq.g_sa.u_core\|lo[0]` |
| To | `mult_shift_add_seq:g_seq.g_sa.u_core\|hi[122]` |
| Data delay | 9.266 ns |
| Clock skew | −0.047 ns |
| Number of logic levels | 2 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 115 | 7.449 ns | 80 % |
| IC (routing) | 114 | 1.618 ns | 17 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 2 % |

All 10 slowest paths start at `lo[0]` and end in `hi[120]`–`hi[127]`.

**Clock skew decides the critical path.** The path to `hi[127]` (Path #2) has a longer data delay (9.565 ns) than Path #1 (9.266 ns). But its clock skew is +0.280 ns: the clock reaches `hi[127]` later, which gives that path more time. Its slack is therefore slightly better (−4.290 ns against −4.318 ns), and the path to `hi[122]` is the critical one. Slack depends on data delay and clock skew together.

**Compared with 64-bit.** Total data delay rose from 5.818 ns to 9.266 ns, about 54 ps per extra bit, in line with the earlier widths. The split changed, though: cell delay grew only 43 ps per bit (previously 58 ps per bit), while routing rose from 0.949 ns to 1.618 ns. The most likely reason is that Quartus limits carry chains on Cyclone IV to about 70 bits by default, so the 129-bit chain is split into segments joined by general routing. Fmax fell 37 % (169.81 → 107.32 MHz), and latency in nanoseconds rose 3.1× (382.8 → 1,202.0 ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 129 cycles |
| Simulated time | 2,595,545 ns |

ModelSim transcript:

```
# WIDTH=128 ARCH=0 : 2012 tests, 0 errors, latency=129 cycles -> PASS
```

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 36 | 30 | 0 | 0 | 348.55 | 9 | 25.8 | `lo[0]` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 60 | 55 | 0 | 0 | 302.76 | 17 | 56.2 | `lo[0]` → `hi[15]` | PASS (2,012 / 2,012) |
| 32 | 109 | 104 | 0 | 0 | 229.1 | 33 | 144.0 | `lo[0]` → `hi[31]` | PASS (2,012 / 2,012) |
| 64 | 206 | 201 | 0 | 0 | 169.81 | 65 | 382.8 | `lo[0]` → `hi[63]` | PASS (2,012 / 2,012) |
| 128 | 399 | 394 | 0 | 0 | 107.32 | 129 | 1,202.0 | `lo[0]` → `hi[122]` | PASS (2,012 / 2,012) |

### Conclusions for the Sequential Shift-and-Add Multiplier

**Resources grow linearly with width.** Logic elements rise from 36 to 399, about 3 per bit: one adder bit, one mux bit and the shift logic. Registers follow 3 × WIDTH + log2(WIDTH + 1) + 2 exactly: `hi`, `lo` and `a_r`, plus the counter and two control flags. Even at 128 bits the design uses only 2 % of the device. No memory bits and **no embedded multipliers** were used at any width, so the hand-built structure was synthesized in every case, not a multiplier inferred by Quartus.

**The critical path is the single adder's carry chain.** At every width the path runs from `lo[0]`, the bit that decides whether to add, through the full carry chain to the top bits of `hi`, with only 2 logic levels. The clock period fits a straight line:

    T ≈ 2.44 ns + 0.054 ns × WIDTH

The constant part (about 2.4 ns) is register overhead and `lo[0]`'s routing; the slope (about 54 ps per bit) is the carry chain. As width grows, the carry chain's share of the path rises from about 51 % at 8 bits to 80 % at 64 and 128 bits.

| WIDTH | Clock period (ns) | Model 2.44 + 0.054 × W (ns) |
|---|---|---|
| 8 | 2.869 | 2.87 |
| 16 | 3.303 | 3.30 |
| 32 | 4.365 | 4.17 |
| 64 | 5.889 | 5.90 |
| 128 | 9.318 | 9.35 |

**Latency in nanoseconds grows almost quadratically.** The cycle count is WIDTH + 1, and each cycle also gets longer with width, so total latency is roughly (WIDTH + 1) × (2.44 + 0.054 × WIDTH) ns. Each doubling of width multiplied latency by 2.2×, 2.6×, 2.7× and 3.1×, approaching the 4× of a purely quadratic trend as the carry chain dominates.

| WIDTH | Latency (ns) | Growth vs. previous width |
|---|---|---|
| 8 | 25.8 | – |
| 16 | 56.2 | 2.2× |
| 32 | 144.0 | 2.6× |
| 64 | 382.8 | 2.7× |
| 128 | 1,202.0 | 3.1× |

**Overall.** This is the minimum-cost design: tiny and simple, with a high clock frequency at small widths. But it is the slowest in latency, because it processes only one multiplier bit per cycle. It is the baseline against which the other architectures will be compared.


## Architecture 2: Sequential Radix-4 Booth Multiplier

`ARCH = 1` · file `mult_booth_r4_seq.v`

### 8-bit multiplication (`WIDTH = 8`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 47 | 22,320 | < 1 % |
| Total registers | 33 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 32 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 47 (0) | 33 (0) |
| └ `mult_booth_r4_seq:g_seq.g_bs.u_core` | 47 (47) | 33 (33) |

**Register count check.** The code has 36 register bits: `hi` (12) + `lo` (10) + `q` (1) + `a_r` (8) + `cnt` (3) + `busy` (1) + `done` (1). Synthesis removed 3 redundant bits, leaving **33**.

<!-- Confirm which 3 bits were removed: Analysis & Synthesis > Optimization Results > Register Statistics > Registers Removed During Synthesis. -->

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **284.58 MHz** |
| Restricted Fmax | 250.0 MHz (limited by the clock pin's maximum I/O toggle rate) |
| Critical path delay (clock period at Fmax) | 3.514 ns |
| Setup slack at the 5 ns target | +1.486 ns |
| Latency | 6 cycles |
| **Latency (ns)** | **6 × 3.514 = 21.1 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_r4_seq:g_seq.g_bs.u_core\|q` |
| To | `mult_booth_r4_seq:g_seq.g_bs.u_core\|hi[7]` |
| Data delay | 3.448 ns |
| Clock skew | −0.061 ns |
| Number of logic levels | 3 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 10 | 1.884 ns | 55 % |
| IC (routing) | 9 | 1.365 ns | 40 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 6 % |

The 10 slowest paths start at `q`, `lo[1]` or `a_r[1]` and end in `hi[5]`, `hi[6]`, `hi[7]` or `hi[10]`.

**Interpretation.** The path starts at the Booth encoder inputs (`q` is the overlap bit, `lo[1]` the upper bit of the pair), not at a single select bit as in Architecture 1:

```verilog
wire [2:0] t   = {lo[1], lo[0], q};                    // Booth encoder inputs
wire       one = t[1] ^ t[0];
wire       two = (t[2] ^ t[1]) & ~(t[1] ^ t[0]);
wire       neg = t[2];
wire [HW-1:0] mag = one ? ax : (two ? (ax << 1) : 0);  // select 0, a or 2a
wire [HW-1:0] sum = hi + (mag ^ {HW{neg}}) + neg;      // negate, then add
```

The encoder, the ×1/×2 select and the negation XOR add one logic level (3 instead of 2) in front of the carry chain. Each cycle is therefore longer than in Architecture 1, but there are fewer cycles.

**Compared with Architecture 1 (8-bit).** Latency fell from 9 to 6 cycles (−33 %), while Fmax fell from 348.55 MHz to 284.58 MHz (−18 %). The net result is **21.1 ns against 25.8 ns, 18 % faster**, for 31 % more logic elements (47 against 36).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 6 cycles |
| Simulated time | 3,932,355 ns |

ModelSim transcript:

```
# WIDTH=8 ARCH=1 : 65536 tests, 0 errors, latency=6 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 85 | 22,320 | < 1 % |
| Total registers | 58 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 64 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** The code has 61 register bits: `hi` (20) + `lo` (18) + `q` (1) + `a_r` (16) + `cnt` (4) + `busy` (1) + `done` (1). Synthesis removed 3 redundant bits, the same number as at 8 bits, leaving **58**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **245.34 MHz** |
| Restricted Fmax | 245.34 MHz (below the 250 MHz clock-pin limit, so limited by the logic) |
| Critical path delay (clock period at Fmax) | 4.076 ns |
| Setup slack at the 5 ns target | +0.924 ns |
| Latency | 10 cycles |
| **Latency (ns)** | **10 × 4.076 = 40.8 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_r4_seq:g_seq.g_bs.u_core\|lo[1]` |
| To | `mult_booth_r4_seq:g_seq.g_bs.u_core\|hi[16]` |
| Data delay | 4.007 ns |
| Clock skew | −0.064 ns |
| Number of logic levels | 3 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 16 | 2.213 ns | 55 % |
| IC (routing) | 15 | 1.595 ns | 40 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 5 % |

Nine of the 10 slowest paths start at `lo[1]` and one at `lo[0]`, both Booth encoder inputs. They end in `hi[14]`, `hi[15]` or `hi[16]`.

**Compared with 8-bit.** The path is the same kind: Booth encoder input → encoder and multiple-select (3 logic levels) → carry chain → upper bits of `hi`. Here it starts at `lo[1]` instead of `q`; both feed the same encoder. The clock period rose from 3.514 ns to 4.076 ns (about 70 ps per extra bit), and Fmax fell 14 % (284.58 → 245.34 MHz).

**Compared with Architecture 1 (16-bit).** Latency fell from 17 to 10 cycles (−41 %), while Fmax fell from 302.76 MHz to 245.34 MHz (−19 %). The net result is **40.8 ns against 56.2 ns, 27 % faster** (the saving was 18 % at 8 bits), for 42 % more logic elements (85 against 60). The advantage grows with width because the cycle saving approaches 50 % (WIDTH/2 + 2 against WIDTH + 1 cycles), while the Fmax penalty stays about the same.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 10 cycles |
| Simulated time | 201,265 ns |

ModelSim transcript:

```
# WIDTH=16 ARCH=1 : 2012 tests, 0 errors, latency=10 cycles -> PASS
```

### 32-bit multiplication (`WIDTH = 32`)

### 64-bit multiplication (`WIDTH = 64`)

### 128-bit multiplication (`WIDTH = 128`)

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 47 | 33 | 0 | 0 | 284.58 | 6 | 21.1 | `q` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 85 | 58 | 0 | 0 | 245.34 | 10 | 40.8 | `lo[1]` → `hi[16]` | PASS (2,012 / 2,012) |
| 32 | 109 | 104 | 0 | 0 | 229.1 | 33 | 144.0 | `lo[0]` → `hi[31]` | PASS (2,012 / 2,012) |
| 64 | 206 | 201 | 0 | 0 | 169.81 | 65 | 382.8 | `lo[0]` → `hi[63]` | PASS (2,012 / 2,012) |
| 128 | 399 | 394 | 0 | 0 | 107.32 | 129 | 1,202.0 | `lo[0]` → `hi[122]` | PASS (2,012 / 2,012) |

## Architecture 3: Sequential Radix-4 Booth Multiplier

### 16-bit multiplication (`WIDTH = 16`)

### 32-bit multiplication (`WIDTH = 32`)

### 64-bit multiplication (`WIDTH = 64`)

### 128-bit multiplication (`WIDTH = 128`)

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 36 | 30 | 0 | 0 | 348.55 | 9 | 25.8 | `lo[0]` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 60 | 55 | 0 | 0 | 302.76 | 17 | 56.2 | `lo[0]` → `hi[15]` | PASS (2,012 / 2,012) |
| 32 | 109 | 104 | 0 | 0 | 229.1 | 33 | 144.0 | `lo[0]` → `hi[31]` | PASS (2,012 / 2,012) |
| 64 | 206 | 201 | 0 | 0 | 169.81 | 65 | 382.8 | `lo[0]` → `hi[63]` | PASS (2,012 / 2,012) |
| 128 | 399 | 394 | 0 | 0 | 107.32 | 129 | 1,202.0 | `lo[0]` → `hi[122]` | PASS (2,012 / 2,012) |
