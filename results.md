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

**Compared with 64-bit.** Total data delay rose from 5.818 ns to 9.266 ns, about 54 ps per extra bit, in line with the earlier widths. The split changed, though: cell delay grew only 43 ps per bit (previously 58 ps per bit), while routing rose from 0.949 ns to 1.618 ns. This is most likely placement variation by the fitter. The 128-bit radix-4 Booth design, whose carry chain is even longer, did not show the same routing increase. Fmax fell 37 % (169.81 → 107.32 MHz), and latency in nanoseconds rose 3.1× (382.8 → 1,202.0 ns).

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

---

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

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 150 | 22,320 | < 1 % |
| Total registers | 107 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** The code has 110 register bits: `hi` (36) + `lo` (34) + `q` (1) + `a_r` (32) + `cnt` (5) + `busy` (1) + `done` (1). Synthesis removed 3 redundant bits, the same number as at 8 and 16 bits, leaving **107**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **218.77 MHz** |
| Restricted Fmax | 218.77 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 4.571 ns |
| Setup slack at the 5 ns target | +0.429 ns |
| Latency | 18 cycles |
| **Latency (ns)** | **18 × 4.571 = 82.3 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_r4_seq:g_seq.g_bs.u_core\|lo[0]` |
| To | `mult_booth_r4_seq:g_seq.g_bs.u_core\|hi[32]` |
| Data delay | 4.856 ns |
| Clock skew | **+0.290 ns** |
| Number of logic levels | 3 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 38 | 3.394 ns | 70 % |
| IC (routing) | 37 | 1.263 ns | 26 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 4 % |

Nine of the 10 slowest paths start at `lo[0]` and one at `lo[1]`, both Booth encoder inputs. They end between `hi[24]` and `hi[32]`.

**Clock skew.** The data delay of Path #1 (4.856 ns) is longer than the clock period (4.571 ns). This is possible because its clock skew is +0.290 ns: the clock reaches the destination register `hi[32]` later than the source, which gives the data extra time. Path #2 (to `hi[27]`) has a shorter data delay (4.503 ns) but a skew of −0.061 ns, and ends with almost the same slack (0.431 ns against 0.429 ns).

**Compared with 16-bit.** The path is the same kind: Booth encoder input → encoder and multiple-select (3 logic levels) → carry chain → upper bits of `hi`. The carry chain's share of the path rose from 55 % to 70 %. Fmax fell 11 % (245.34 → 218.77 MHz).

**Compared with Architecture 1 (32-bit).** Latency fell from 33 to 18 cycles (−45 %), while Fmax fell only 5 % (229.1 → 218.77 MHz). The net result is **82.3 ns against 144.0 ns, 43 % faster**, for 38 % more logic elements (150 against 109). The Fmax penalty, about 18–19 % at 8 and 16 bits, shrinks to 5 % here: the Booth encoder adds a roughly fixed delay in front of the carry chain, and at 32 bits the carry chain (only 4 bits longer than in Architecture 1) dominates both designs.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 18 cycles |
| Simulated time | 362,225 ns |

ModelSim transcript:

```
# WIDTH=32 ARCH=1 : 2012 tests, 0 errors, latency=18 cycles -> PASS
```

### 64-bit multiplication (`WIDTH = 64`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 273 | 22,320 | 1 % |
| Total registers | 204 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** The code has 207 register bits: `hi` (68) + `lo` (66) + `q` (1) + `a_r` (64) + `cnt` (6) + `busy` (1) + `done` (1). Synthesis removed 3 redundant bits, the same number as at every other width, leaving **204**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **156.59 MHz** |
| Restricted Fmax | 156.59 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 6.386 ns |
| Setup slack at the 5 ns target | −1.386 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 34 cycles |
| **Latency (ns)** | **34 × 6.386 = 217.1 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_r4_seq:g_seq.g_bs.u_core\|q` |
| To | `mult_booth_r4_seq:g_seq.g_bs.u_core\|hi[59]` |
| Data delay | 6.326 ns |
| Clock skew | −0.055 ns |
| Number of logic levels | 3 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 64 | 5.077 ns | 80 % |
| IC (routing) | 63 | 1.050 ns | 17 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 3 % |

The 10 slowest paths start at `q` or `lo[0]`, both Booth encoder inputs, and end between `hi[57]` and `hi[64]`.

**Clock skew.** The critical path ends at `hi[59]`, not at the top bits. Paths to `hi[63]` and `hi[64]` have longer data delays (up to 6.565 ns), but their clock skew is +0.297 ns, against −0.055 ns for `hi[59]`, which gives them slightly better slack.

**Compared with 32-bit.** The path is the same kind: Booth encoder input → encoder and multiple-select (3 logic levels) → carry chain → upper bits of `hi`. The carry chain's share of the path rose from 70 % to 80 %. Fmax fell 28 % (218.77 → 156.59 MHz).

**Compared with Architecture 1 (64-bit).** Latency fell from 65 to 34 cycles (−48 %), while Fmax fell 8 % (169.81 → 156.59 MHz). The net result is **217.1 ns against 382.8 ns, 43 % faster**, the same saving as at 32 bits, for 33 % more logic elements (273 against 206).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 34 cycles |
| Simulated time | 684,145 ns |

ModelSim transcript:

```
# WIDTH=64 ARCH=1 : 2012 tests, 0 errors, latency=34 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 535 | 22,320 | 2 % |
| Total registers | 397 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** The code has 400 register bits: `hi` (132) + `lo` (130) + `q` (1) + `a_r` (128) + `cnt` (7) + `busy` (1) + `done` (1). Synthesis removed 3 redundant bits, the same number as at every other width, leaving **397**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **97.86 MHz** |
| Restricted Fmax | 97.86 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 10.219 ns |
| Setup slack at the 5 ns target | −5.219 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 66 cycles |
| **Latency (ns)** | **66 × 10.219 = 674.5 ns** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_r4_seq:g_seq.g_bs.u_core\|q` |
| To | `mult_booth_r4_seq:g_seq.g_bs.u_core\|hi[123]` |
| Data delay | 10.150 ns |
| Clock skew | −0.064 ns |
| Number of logic levels | 3 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 128 | 8.548 ns | 84 % |
| IC (routing) | 127 | 1.403 ns | 14 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 2 % |

The 10 slowest paths start at `q` or `lo[0]`, both Booth encoder inputs, and end between `hi[122]` and `hi[128]`.

**Clock skew.** As at 64 bits, the critical path ends below the top bits. Paths to `hi[127]` and `hi[128]` have longer data delays (up to 10.421 ns), but their clock skew is +0.288 ns, against −0.064 ns for `hi[123]`.

**Compared with 64-bit.** The path is the same kind: Booth encoder input → encoder and multiple-select (3 logic levels) → carry chain → upper bits of `hi`. Cell delay rose from 5.077 ns to 8.548 ns, about 54 ps per extra bit, while routing stayed low (1.050 → 1.403 ns). The carry chain now makes up 84 % of the path. Fmax fell 38 % (156.59 → 97.86 MHz).

**Compared with Architecture 1 (128-bit).** Latency fell from 129 to 66 cycles (−49 %), while Fmax fell 9 % (107.32 → 97.86 MHz). The net result is **674.5 ns against 1,202.0 ns, 44 % faster**, for 34 % more logic elements (535 against 399).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 66 cycles |
| Simulated time | 1,327,985 ns |

ModelSim transcript:

```
# WIDTH=128 ARCH=1 : 2012 tests, 0 errors, latency=66 cycles -> PASS
```

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 47 | 33 | 0 | 0 | 284.58 | 6 | 21.1 | `q` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 85 | 58 | 0 | 0 | 245.34 | 10 | 40.8 | `lo[1]` → `hi[16]` | PASS (2,012 / 2,012) |
| 32 | 150 | 107 | 0 | 0 | 218.77 | 18 | 82.3 | `lo[0]` → `hi[32]` | PASS (2,012 / 2,012) |
| 64 | 273 | 204 | 0 | 0 | 156.59 | 34 | 217.1 | `q` → `hi[59]` | PASS (2,012 / 2,012) |
| 128 | 535 | 397 | 0 | 0 | 97.86 | 66 | 674.5 | `q` → `hi[123]` | PASS (2,012 / 2,012) |

### Conclusions for the Sequential Radix-4 Booth Multiplier

**Resources grow linearly with width.** Logic elements rise from 47 to 535, about 4.2 per bit, against about 3 for Architecture 1. The extra logic is the Booth encoder, the ×1/×2 multiple select and the negation XOR. Registers are about 3 × WIDTH plus a few control bits; synthesis removed exactly 3 redundant bits at every width. Even at 128 bits the design uses only 2 % of the device. No memory bits and **no embedded multipliers** were used at any width.

**The critical path is the Booth encoder followed by the carry chain.** At every width it starts at a Booth encoder input (`q`, `lo[0]` or `lo[1]`) and passes through 3 logic levels (encoder → multiple select and negation → carry chain), one more than Architecture 1. The clock period fits approximately:

    T ≈ 3.07 ns + 0.056 ns × WIDTH

The slope (about 55 ps per bit) is the same carry chain as in Architecture 1. The constant part is about 0.6 ns larger, which is the cost of the Booth encoder. As width grows, the carry chain's share of the path rises from 55 % at 8 bits to 84 % at 128 bits. From 32 bits on, clock skew of about +0.29 ns on some destination registers means the critical path ends a few bits below the top of `hi`.

**Latency halves in cycles and nearly halves in nanoseconds.** The cycle count is WIDTH/2 + 2, against WIDTH + 1 for Architecture 1.

## Architecture 1 vs. Architecture 2

| WIDTH | Fmax A1 / A2 (MHz) | Latency A1 / A2 (ns) | Latency saving | Logic elements A1 / A2 | Extra logic | Area × delay A1 / A2 (LE·ns) |
|---|---|---|---|---|---|---|
| 8 | 348.55 / 284.58 | 25.8 / 21.1 | −18 % | 36 / 47 | +31 % | **929** / 992 |
| 16 | 302.76 / 245.34 | 56.2 / 40.8 | −27 % | 60 / 85 | +42 % | **3,372** / 3,468 |
| 32 | 229.1 / 218.77 | 144.0 / 82.3 | −43 % | 109 / 150 | +38 % | 15,696 / **12,345** |
| 64 | 169.81 / 156.59 | 382.8 / 217.1 | −43 % | 206 / 273 | +33 % | 78,857 / **59,268** |
| 128 | 107.32 / 97.86 | 1,202.0 / 674.5 | −44 % | 399 / 535 | +34 % | 479,598 / **360,858** |

**Booth is faster at every width.** The Booth encoder adds a fixed delay of about 0.6 ns in front of the carry chain, while both designs share the same carry-chain slope. That fixed penalty costs 18–19 % in Fmax at 8 and 16 bits, but only 5–9 % from 32 bits on, where the carry chain dominates. Meanwhile the cycle count is almost halved. The latency saving therefore grows from 18 % at 8 bits to about 43–44 % from 32 bits on, approaching the 50 % limit set by processing two bits per cycle.

**The crossover is at 32 bits.** At 8 and 16 bits, Architecture 1 has the better area × delay product: Booth's extra logic (+31–42 %) costs more than its latency saving. From 32 bits on, Booth wins on area × delay, by about 21–25 %.

**Recommendation.** For the lowest cost, Architecture 1. For lower latency at almost the same cost, Architecture 2, especially at 32 bits and above, where it is about 43 % faster for about a third more logic and is also the more efficient design overall.

---

## Architecture 3: Carry-Save Array Multiplier (combinational)

`ARCH = 2` · files `mult_array_csa.v`, `csa.v`

The whole pencil-and-paper multiplication built in hardware at once. All `WIDTH` partial products (`a AND b[i]`, shifted by `i`) are generated in parallel. They are added row by row through a chain of carry-save adders (3:2 compressors, with no carry propagation inside a row). One final carry-propagate adder (CPA) then produces the product. The core is purely combinational. `int_mult_top` registers its inputs and output, so the latency is 2 cycles, and a **new multiplication can start every cycle**.

**Throughput** (multiplications per µs) is shown from this architecture on. For the sequential designs it is Fmax ÷ latency in cycles; for this one it is Fmax.

### 8-bit multiplication (`WIDTH = 8`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 160 | 22,320 | < 1 % |
| Total registers | 34 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 32 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 160 (33) | 34 (34) |
| └ `mult_array_csa:g_comb.g_arr.u_core` | 149 (54) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[1].u_csa` | 7 | 0 |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[2].u_csa` | 17 | 0 |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[3].u_csa` | 15 | 0 |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[4]` … `g_row[7]` | 14 each | 0 |

**Register count check.** All 34 registers are in `int_mult_top`: input registers `a_r` (8) + `b_r` (8), output register `p_r` (16), and valid flags `v1` + `v2` (2). The multiplier core has **no registers**; it is purely combinational. The 54 logic cells directly in `mult_array_csa` are the partial-product AND gates and the final adder. Row 1 is smaller than the others because its carry input is constant zero, so it simplifies.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **167.08 MHz** |
| Restricted Fmax | 167.08 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 5.985 ns |
| Setup slack at the 5 ns target | −0.985 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 5.985 = 12.0 ns** |
| **Throughput** | **167.1 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[0]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[15]` (output register in `int_mult_top`) |
| Data delay | 6.259 ns |
| Clock skew | +0.279 ns |
| Number of logic levels | **8** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 17 | 3.022 ns | 48 % |
| IC (routing) | 16 | 3.038 ns | 49 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 3 % |

The 10 slowest paths start at `b_r[0]`, `b_r[1]`, `b_r[2]`, `a_r[3]` or `a_r[6]` and end in `p_r[13]`, `p_r[14]` or `p_r[15]`.

**Interpretation.** The path runs through the whole array: `b_r[0]` builds partial-product row 0 (AND gates), the signal passes down all 7 carry-save rows, then through the final carry-propagate adder into the top product bit `p_r[15]`. Each CSA row is a full adder built from LUTs, so between rows the signal travels over **general routing**, not the dedicated carry chain used by Architectures 1 and 2. That explains both the 8 logic levels (against 2–3) and the routing share of about half the delay (49 %, against about 40 %). The data delay (6.259 ns) is longer than the clock period (5.985 ns) because of the +0.279 ns clock skew.

**Compared with Architectures 1 and 2 (8-bit).** Fmax is lower (167.08 MHz, against 348.55 and 284.58 MHz) because the whole multiplication must fit in one clock period. But there are only 2 cycles, so latency is **12.0 ns: 54 % less than Architecture 1 (25.8 ns) and 43 % less than Architecture 2 (21.1 ns)**. Throughput is 167.1 multiplications/µs, about 4.3× Architecture 1 (38.7) and 3.5× Architecture 2 (47.4). The cost is logic: 160 logic elements, 4.4× Architecture 1 and 3.4× Architecture 2.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 873,675 ns |

ModelSim transcript:

```
# WIDTH=8 ARCH=2 : 65536 tests, 0 errors, latency=2 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 700 | 22,320 | 3 % |
| Total registers | 66 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 64 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 700 (62) | 66 (66) |
| └ `mult_array_csa:g_comb.g_arr.u_core` | 679 (234) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[1].u_csa` | 13 | 0 |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[2].u_csa` | 39 | 0 |
| &nbsp;&nbsp;&nbsp;└ `csa:g_row[3]` … `g_row[15]` | 29–32 each | 0 |

**Register count check.** All 66 registers are in `int_mult_top`: `a_r` (16) + `b_r` (16) + `p_r` (32) + `v1` + `v2` (2). The core has no registers. As at 8 bits, row 1 is smallest because its carry input is constant zero.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **82.47 MHz** |
| Restricted Fmax | 82.47 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 12.126 ns |
| Setup slack at the 5 ns target | −7.126 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 12.126 = 24.3 ns** |
| **Throughput** | **82.5 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[0]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[31]` (output register in `int_mult_top`) |
| Data delay | 12.386 ns |
| Clock skew | +0.265 ns |
| Number of logic levels | **16** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 33 | 4.962 ns | 40 % |
| IC (routing) | 32 | 7.225 ns | **58 %** |
| uTco (register clock-to-output) | 1 | 0.199 ns | 2 % |

Eight of the 10 slowest paths start at `b_r[0]` and two at `a_r[6]`. All end in `p_r[30]` or `p_r[31]`.

**Compared with 8-bit.** The path is the same: `b_r[0]` → partial-product row 0 → all 15 CSA rows → final adder → top product bit. It confirms the two scaling laws of the array multiplier:

- **Delay grows linearly with WIDTH.** Logic levels doubled (8 → 16) and the clock period grew 2.03× (5.985 → 12.126 ns), so Fmax roughly halved (167.08 → 82.47 MHz).
- **Logic grows with WIDTH².** Logic elements grew 4.4× (160 → 700).

Routing became the largest part of the delay (49 % → 58 %). Each CSA row is a LUT-based full adder connected to the next row over general routing, so every extra row adds a routing hop. The dedicated carry chain is used only in the final adder.

**Compared with Architectures 1 and 2 (16-bit).** Latency is **24.3 ns: 57 % less than Architecture 1 (56.2 ns) and 40 % less than Architecture 2 (40.8 ns)**. Throughput is 82.5 multiplications/µs, 4.6× Architecture 1 (17.8) and 3.4× Architecture 2 (24.5). The cost is 700 logic elements, 11.7× Architecture 1 and 8.2× Architecture 2. The area × delay product (17,010 LE·ns) is about 5× worse than either sequential design (3,372 and 3,468 LE·ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

ModelSim transcript:

```
# WIDTH=16 ARCH=2 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 32-bit multiplication (`WIDTH = 32`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 2,951 | 22,320 | 13 % |
| Total registers | 130 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 2,951 (127) | 130 (130) |
| └ `mult_array_csa:g_comb.g_arr.u_core` | 2,903 (980) | 0 (0) |

**Register count check.** All 130 registers are in `int_mult_top`: `a_r` (32) + `b_r` (32) + `p_r` (64) + `v1` + `v2` (2). The core has no registers.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **42.19 MHz** |
| Restricted Fmax | 42.19 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 23.703 ns |
| Setup slack at the 5 ns target | −18.703 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 23.703 = 47.4 ns** |
| **Throughput** | **42.2 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[0]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[63]` (output register in `int_mult_top`) |
| Data delay | 23.958 ns |
| Clock skew | +0.260 ns |
| Number of logic levels | **32** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 53 | 9.162 ns | 38 % |
| IC (routing) | 52 | 14.597 ns | **61 %** |
| uTco (register clock-to-output) | 1 | 0.199 ns | 1 % |

All 10 slowest paths start at `b_r[0]` and end in `p_r[62]` or `p_r[63]`.

**Compared with 16-bit.** The same path through all 31 CSA rows and the final adder. The scaling laws hold again: logic levels equal WIDTH (32), the clock period grew 1.95× (12.126 → 23.703 ns) so Fmax roughly halved (82.47 → 42.19 MHz), and logic elements grew 4.2× (700 → 2,951). Routing now makes up 61 % of the delay.

**Compared with Architectures 1 and 2 (32-bit).** Latency is **47.4 ns: 67 % less than Architecture 1 (144.0 ns) and 42 % less than Architecture 2 (82.3 ns)**. Throughput is 42.2 multiplications/µs, 6.1× Architecture 1 (6.9) and 3.5× Architecture 2 (12.2). The cost is 2,951 logic elements, 27× Architecture 1 and 20× Architecture 2. The area × delay product (139,877 LE·ns) is about 9–11× worse than the sequential designs (15,696 and 12,345 LE·ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

The simulated time is the same as at 16 bits. The design accepts one test per cycle, and the testbench's random pauses follow the same sequence on every run (fixed random seed), so 2,012 tests take the same number of cycles at any width.

ModelSim transcript:

```
# WIDTH=32 ARCH=2 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```
### 64-bit multiplication (`WIDTH = 64`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 12,021 | 22,320 | **54 %** |
| Total registers | 258 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 12,021 (257) | 258 (258) |
| └ `mult_array_csa:g_comb.g_arr.u_core` | 11,921 (4,006) | 0 (0) |

**Register count check.** All 258 registers are in `int_mult_top`: `a_r` (64) + `b_r` (64) + `p_r` (128) + `v1` + `v2` (2). The core has no registers.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **21.34 MHz** |
| Restricted Fmax | 21.34 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 46.866 ns |
| Setup slack at the 5 ns target | −41.866 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 46.866 = 93.7 ns** |
| **Throughput** | **21.3 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[1]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[127]` (output register in `int_mult_top`) |
| Data delay | 47.106 ns |
| Clock skew | +0.245 ns |
| Number of logic levels | **64** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 115 | 16.091 ns | 34 % |
| IC (routing) | 114 | 30.816 ns | **65 %** |
| uTco (register clock-to-output) | 1 | 0.199 ns | < 1 % |

All 10 slowest paths start at `b_r[1]` and end in `p_r[126]` or `p_r[127]`.

**Compared with 32-bit.** The same path through the full array; it starts at `b_r[1]` instead of `b_r[0]`, another partial-product select bit at the top of the array, due to placement. The scaling laws hold again: logic levels equal WIDTH (64), the clock period grew 1.98× (23.703 → 46.866 ns) so Fmax halved (42.19 → 21.34 MHz), and logic elements grew 4.07× (2,951 → 12,021), now over half the device. Routing makes up 65 % of the delay.

**Compared with Architectures 1 and 2 (64-bit).** Latency is **93.7 ns: 76 % less than Architecture 1 (382.8 ns) and 57 % less than Architecture 2 (217.1 ns)**. Throughput is 21.3 multiplications/µs, 8.2× Architecture 1 (2.6) and 4.6× Architecture 2 (4.6). The cost is 12,021 logic elements, 58× Architecture 1 and 44× Architecture 2. The area × delay product (1,126,368 LE·ns) is 14–19× worse than the sequential designs (78,857 and 59,268 LE·ns).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns (same as 16 and 32 bits; see the note under 32-bit) |

ModelSim transcript:

```
# WIDTH=64 ARCH=2 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

**Result: does not fit on the EP4CE22F17C6.** Analysis & Synthesis succeeded, but the Fitter failed.

#### Resources

| Resource | Needed | Available | Utilization |
|---|---|---|---|
| Total logic elements | 48,777 | 22,320 | **219 %** |
| Total registers | 514 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `a_r` (128) + `b_r` (128) + `p_r` (256) + `v1` + `v2` (2) = **514**.

Fitter error:

```
Error (170011): Design contains 49031 blocks of type combinational node.  However, the device contains only 22320 blocks.
Error (171000): Can't fit design in device
```

The Fitter Resource Utilization by Entity table shows 0 logic cells, because the Fitter stopped before placement. The logic-element count above comes from Analysis & Synthesis. Logic grew 4.06× from 64 bits (12,021 → 48,777), following the WIDTH² trend.

#### Timing

No timing results are available, because timing analysis requires a placed design.

**Estimate, extrapolated from 8–64 bits (not measured).** The clock period has been about 0.74 ns × WIDTH at every width, which gives:

| Metric | Estimated value |
|---|---|
| Clock period | ≈ 94 ns |
| Fmax | ≈ 10.6 MHz |
| Latency | ≈ 2 × 94 = 188 ns |

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns (same as other widths; see the note under 32-bit) |

ModelSim transcript:

```
# WIDTH=128 ARCH=2 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

The design is functionally correct at 128 bits; it is simply too large for this device.

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Throughput (mult/µs) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|---|
| 8 | 160 | 34 | 0 | 0 | 167.08 | 2 | 12.0 | 167.1 | `b_r[0]` → `p_r[15]` | PASS (65,536 / 65,536) |
| 16 | 700 | 66 | 0 | 0 | 82.47 | 2 | 24.3 | 82.5 | `b_r[0]` → `p_r[31]` | PASS (2,012 / 2,012) |
| 32 | 2,951 | 130 | 0 | 0 | 42.19 | 2 | 47.4 | 42.2 | `b_r[0]` → `p_r[63]` | PASS (2,012 / 2,012) |
| 64 | 12,021 | 258 | 0 | 0 | 21.34 | 2 | 93.7 | 21.3 | `b_r[1]` → `p_r[127]` | PASS (2,012 / 2,012) |
| 128 | 48,777 (219 %) | 514 | 0 | 0 | **does not fit** (est. ≈ 10.6) | 2 | est. ≈ 188 | est. ≈ 10.6 | – | PASS (2,012 / 2,012) |

### Conclusions for the Carry-Save Array Multiplier

**Logic grows with WIDTH².** Logic elements follow about 3 × WIDTH², growing about 4× each time the width doubles. At 64 bits the design already uses 54 % of the device; at 128 bits it needs 219 % and does not fit. The registers are only the input and output registers in `int_mult_top` (4 × WIDTH + 2); the core has none. No memory bits and **no embedded multipliers** were used at any width.

**Delay grows linearly with WIDTH, about 0.74 ns per bit.** The critical path always runs from a partial-product select bit (`b_r[0]` or `b_r[1]`) through every carry-save row and the final adder to the top product bit. The number of logic levels equals WIDTH at every width (8, 16, 32, 64), and the clock period fits:

    T ≈ 0.74 ns × WIDTH

| WIDTH | Clock period (ns) | Period per bit (ns) | Routing share |
|---|---|---|---|
| 8 | 5.985 | 0.748 | 49 % |
| 16 | 12.126 | 0.758 | 58 % |
| 32 | 23.703 | 0.741 | 61 % |
| 64 | 46.866 | 0.732 | 65 % |

Each extra bit adds one CSA row, about 0.74 ns: about 14× the ~0.054 ns per bit of the dedicated carry chain used by Architectures 1 and 2. Each row is a LUT-based full adder connected to the next row over general routing, and routing grows to 65 % of the delay.

**Latency grows linearly, so the advantage over the sequential designs grows with width.** With only 2 cycles, latency is 2 × T, which is proportional to WIDTH. The sequential designs grow roughly with WIDTH², so the array's latency saving rises from 54 % to 76 % against Architecture 1, and from 43 % to 57 % against Architecture 2, between 8 and 64 bits.

**Overall.** The lowest latency and by far the highest throughput (a new result every cycle), paid for with WIDTH² logic. It is practical on this device up to 64 bits only.

## Comparison of Architectures 1–3

**Latency (ns)**

| WIDTH | A1 Shift-and-add | A2 Radix-4 Booth | A3 CSA array |
|---|---|---|---|
| 8 | 25.8 | 21.1 | **12.0** |
| 16 | 56.2 | 40.8 | **24.3** |
| 32 | 144.0 | 82.3 | **47.4** |
| 64 | 382.8 | 217.1 | **93.7** |
| 128 | 1,202.0 | **674.5** | does not fit (est. ≈ 188) |

**Throughput (multiplications/µs)**

| WIDTH | A1 | A2 | A3 |
|---|---|---|---|
| 8 | 38.7 | 47.4 | **167.1** |
| 16 | 17.8 | 24.5 | **82.5** |
| 32 | 6.9 | 12.2 | **42.2** |
| 64 | 2.6 | 4.6 | **21.3** |
| 128 | 0.83 | **1.48** | does not fit |

**Logic elements**

| WIDTH | A1 | A2 | A3 |
|---|---|---|---|
| 8 | **36** | 47 | 160 |
| 16 | **60** | 85 | 700 |
| 32 | **109** | 150 | 2,951 |
| 64 | **206** | 273 | 12,021 |
| 128 | **399** | 535 | 48,777 (does not fit) |

**Area × delay (LE·ns, lower is better)**

| WIDTH | A1 | A2 | A3 |
|---|---|---|---|
| 8 | **929** | 992 | 1,920 |
| 16 | **3,372** | 3,468 | 17,010 |
| 32 | 15,696 | **12,345** | 139,877 |
| 64 | 78,857 | **59,268** | 1,126,368 |
| 128 | 479,598 | **360,858** | – |

**Findings**

- **Lowest cost:** Architecture 1 at every width. Logic grows linearly, about 3 LEs per bit.
- **Most efficient (area × delay):** Architecture 1 at 8 and 16 bits; Architecture 2 from 32 bits on.
- **Lowest latency and highest throughput:** Architecture 3 up to 64 bits, 2–8× the throughput of the sequential designs. Its WIDTH² logic makes its area × delay the worst of the three, and it does not fit at 128 bits.
- **At 128 bits on this device,** Architecture 2 is the fastest design that fits.
- **The limiting delay differs by structure.** The sequential designs are limited by one carry chain on the dedicated fast carry logic (about 0.054 ns per bit). The array is limited by WIDTH rows of LUT-based adders over general routing (about 0.74 ns per bit).

---

## Architecture 4: Radix-4 Booth + Wallace Tree Multiplier (combinational)

`ARCH = 3` · files `mult_booth_wallace.v`, `booth_r4_ppgen.v`, `wallace_tree.v`, `csa.v`

A parallel multiplier that attacks both weaknesses of the array (Architecture 3):

1. **Radix-4 Booth recoding** cuts the number of partial-product rows from WIDTH to WIDTH/2 + 2.
2. **A Wallace tree** adds the rows in parallel groups of three with carry-save adders. Each level turns N rows into about 2N/3, so the number of levels grows **logarithmically** with WIDTH, instead of linearly as in the array's chain.
3. **A final carry-propagate adder** adds the last two rows.

Like Architecture 3, the core is combinational: `int_mult_top` registers its inputs and output, the latency is 2 cycles, and a new multiplication can start every cycle.

| WIDTH | Booth rows | Wallace levels | Array rows in series (A3) |
|---|---|---|---|
| 8 | 6 | 3 | 7 |
| 16 | 10 | 5 | 15 |
| 32 | 18 | 6 | 31 |
| 64 | 34 | 8 | 63 |
| 128 | 66 | 10 | 127 |

### 8-bit multiplication (`WIDTH = 8`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 160 | 22,320 | < 1 % |
| Total registers | 34 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 32 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 160 (34) | 34 (34) |
| └ `mult_booth_wallace:g_comb.g_bw.u_core` | 143 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 57 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree:u_tree` (level 1: 6 → 4 rows) | 86 (0) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]`, `g_csa[1]` | 19, 13 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree:g_level.u_next` (level 2: 4 → 3 rows) | 54 (0) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]` | 25 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree:g_level.u_next` (level 3: 3 → 2 rows) | 29 (0) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]` | 29 | 0 |

**Register count check.** All 34 registers are in `int_mult_top`: `a_r` (8) + `b_r` (8) + `p_r` (16) + `v1` + `v2` (2). The core has no registers.

**Structure check.** The hierarchy matches the design: Booth produces 6 rows, and the Wallace tree reduces them in 3 levels (6 → 4 → 3 → 2), with 2, 1 and 1 carry-save adders. The final adder (`p = s + c`) has no logic cells of its own (`mult_booth_wallace` shows 143 (0)). Quartus appears to have merged it into the last Wallace level's logic cells.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **192.94 MHz** |
| Restricted Fmax | 192.94 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 5.183 ns |
| Setup slack at the 5 ns target | −0.183 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 5.183 = 10.4 ns** |
| **Throughput** | **192.9 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[4]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[15]` (output register in `int_mult_top`) |
| Data delay | 5.469 ns |
| Clock skew | +0.291 ns |
| Number of logic levels | **6** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 13 | 2.545 ns | 47 % |
| IC (routing) | 12 | 2.725 ns | 50 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 4 % |

The 10 slowest paths start at `b_r[2]`, `b_r[4]` or `b_r[5]` and end in `p_r[13]`, `p_r[14]` or `p_r[15]`.

**Interpretation.** The path starts at multiplier bits that feed the Booth encoder: `b_r[3]`–`b_r[5]` form Booth digit 2. It passes through the encoder and multiple-select logic, the 3 Wallace levels, and the final adder into the top product bit. That is 6 logic levels, against 8 for the array at this width. Routing is about half the delay, as in the array, because the carry-save adders are LUT-based and connected over general routing.

**Compared with Architecture 3 (8-bit).** The same logic count (160 LEs), but Fmax is 15 % higher (167.08 → 192.94 MHz), so latency falls 13 % (12.0 → 10.4 ns). The gain is small at 8 bits because the array has only 7 rows here, and the Booth encoder adds logic levels of its own. The tree's advantage should grow with width (see the table above).

**Compared with Architectures 1 and 2 (8-bit).** Latency is 60 % less than Architecture 1 (25.8 ns) and 51 % less than Architecture 2 (21.1 ns). Throughput is 192.9 multiplications/µs, the highest so far. The area × delay product is 1,664 LE·ns: better than the array (1,920), but still worse than the sequential designs (929 and 992).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 873,675 ns |

ModelSim transcript:

```
# WIDTH=8 ARCH=3 : 65536 tests, 0 errors, latency=2 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 639 | 22,320 | 3 % |
| Total registers | 66 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 64 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Rows in → out |
|---|---|---|
| `int_mult_top` | 639 (65) | – |
| └ `mult_booth_wallace:g_comb.g_bw.u_core` | 603 (0) | – |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 248 | 10 Booth rows |
| &nbsp;&nbsp;&nbsp;└ Wallace level 1 (3 CSAs) | 34 + 40 + 31 | 10 → 7 |
| &nbsp;&nbsp;&nbsp;└ Wallace level 2 (2 CSAs) | 43 + 38 | 7 → 5 |
| &nbsp;&nbsp;&nbsp;└ Wallace level 3 (1 CSA) | 47 | 5 → 4 |
| &nbsp;&nbsp;&nbsp;└ Wallace level 4 (1 CSA) | 43 | 4 → 3 |
| &nbsp;&nbsp;&nbsp;└ Wallace level 5 (1 CSA + merged final adder) | 79 | 3 → 2 → product |

**Register count check.** All 66 registers are in `int_mult_top`: `a_r` (16) + `b_r` (16) + `p_r` (32) + `v1` + `v2` (2). The core has no registers.

**Structure check.** Booth produces 10 rows, and the Wallace tree reduces them in 5 levels, as designed. The last level has 79 cells, about twice the other single-CSA levels (43–47). It holds one CSA plus the 32-bit final adder, which Quartus merged into it; this is why `mult_booth_wallace` itself shows 0 cells.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **132.49 MHz** |
| Restricted Fmax | 132.49 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 7.548 ns |
| Setup slack at the 5 ns target | −2.548 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 7.548 = 15.1 ns** |
| **Throughput** | **132.5 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[9]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[31]` (output register in `int_mult_top`) |
| Data delay | 7.825 ns |
| Clock skew | +0.282 ns |
| Number of logic levels | **7** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 30 | 3.241 ns | 41 % |
| IC (routing) | 29 | 4.385 ns | 56 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 3 % |

The 10 slowest paths start at various multiplier bits (`b_r[1]`, `b_r[3]`, `b_r[7]`, `b_r[9]`, `b_r[10]`, `b_r[11]`) or at `a_r[7]`, and end in `p_r[29]`–`p_r[31]`.

**Interpretation.** `b_r[9]` feeds Booth digits 4 and 5. The path goes through the Booth encoder and multiple select, the 5 Wallace levels, and the final adder into the top product bit: 7 logic levels, against 16 for the array at this width. The slowest paths start at many different multiplier bits, because every Booth row passes through a similar number of tree levels; in the array, the first row is always the slowest. Routing makes up 56 % of the delay, as the tree's carry-save adders are LUT-based.

**Compared with 8-bit.** The clock period grew only 1.46× (5.183 → 7.548 ns), against 2.03× for the array over the same step, because the tree's depth grows logarithmically (3 → 5 levels). Logic grew 4.0× (160 → 639): it still scales with WIDTH², like the array.

**Compared with Architecture 3 (16-bit).** Fmax is **61 % higher** (82.47 → 132.49 MHz), so latency is 38 % lower (24.3 → 15.1 ns), with 9 % fewer logic elements (700 → 639). Logic levels fell from 16 to 7.

**Compared with Architectures 1 and 2 (16-bit).** Latency is 73 % less than Architecture 1 (56.2 ns) and 63 % less than Architecture 2 (40.8 ns). Throughput is 132.5 multiplications/µs, against 17.8 and 24.5. The area × delay product is 9,649 LE·ns: much better than the array (17,010), but still about 3× the sequential designs (3,372 and 3,468).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

ModelSim transcript:

```
# WIDTH=16 ARCH=3 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```
### 32-bit multiplication (`WIDTH = 32`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 2,317 | 22,320 | 10 % |
| Total registers | 130 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 2,317 (125) | 130 (130) |
| └ `mult_booth_wallace:g_comb.g_bw.u_core` | 2,244 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` (18 Booth rows) | 936 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree:u_tree` (6 levels + final adder) | 1,308 | 0 |

**Register count check.** All 130 registers are in `int_mult_top`: `a_r` (32) + `b_r` (32) + `p_r` (64) + `v1` + `v2` (2). The core has no registers.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **98.91 MHz** |
| Restricted Fmax | 98.91 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 10.110 ns |
| Setup slack at the 5 ns target | −5.110 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 10.110 = 20.2 ns** |
| **Throughput** | **98.9 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[7]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[63]` (output register in `int_mult_top`) |
| Data delay | 10.371 ns |
| Clock skew | +0.266 ns |
| Number of logic levels | **9** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 48 | 5.097 ns | 49 % |
| IC (routing) | 47 | 5.075 ns | 49 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 2 % |

The 10 slowest paths start at various multiplier bits (`b_r[2]`, `b_r[5]`, `b_r[7]`, `b_r[14]`, `b_r[17]`) and end in `p_r[61]`–`p_r[63]`.

**Interpretation.** The same structure as at 16 bits: a Booth encoder input → encoder and multiple select → 6 Wallace levels (18 → 12 → 8 → 6 → 4 → 3 → 2 rows) → final adder → top product bit, for 9 logic levels against 32 for the array. As at 16 bits, the slowest paths start at many different multiplier bits, because all Booth rows pass through a similar depth of tree. The cell share of the delay rose from 41 % to 49 %: the final adder is now 64 bits long, and its carry chain makes up a growing part of the path.

**Compared with 16-bit.** The clock period grew only 1.34× (7.548 → 10.110 ns), against 1.95× for the array over the same step. Logic grew 3.63× (639 → 2,317).

**Compared with Architecture 3 (32-bit).** Fmax is **2.34× higher** (42.19 → 98.91 MHz), so latency is 57 % lower (47.4 → 20.2 ns), with 21 % fewer logic elements (2,951 → 2,317). Logic levels fell from 32 to 9. The tree's advantage over the array keeps growing with width: +15 % Fmax at 8 bits, +61 % at 16 bits, +134 % at 32 bits.

**Compared with Architectures 1 and 2 (32-bit).** Latency is 86 % less than Architecture 1 (144.0 ns) and 75 % less than Architecture 2 (82.3 ns). Throughput is 98.9 multiplications/µs, against 6.9 and 12.2. The area × delay product is 46,803 LE·ns: 3× better than the array (139,877), but still 3–4× the sequential designs (15,696 and 12,345).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

ModelSim transcript:

```
# WIDTH=32 ARCH=3 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 64-bit multiplication (`WIDTH = 64`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 8,454 | 22,320 | **38 %** |
| Total registers | 258 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 8,454 (255) | 258 (258) |
| └ `mult_booth_wallace:g_comb.g_bw.u_core` | 8,310 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` (34 Booth rows) | 3,470 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree:u_tree` (8 levels + final adder) | 4,840 | 0 |

**Register count check.** All 258 registers are in `int_mult_top`: `a_r` (64) + `b_r` (64) + `p_r` (128) + `v1` + `v2` (2). The core has no registers.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **65.68 MHz** |
| Restricted Fmax | 65.68 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 15.226 ns |
| Setup slack at the 5 ns target | −10.226 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 15.226 = 30.5 ns** |
| **Throughput** | **65.7 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[15]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[127]` (output register in `int_mult_top`) |
| Data delay | 15.482 ns |
| Clock skew | +0.261 ns |
| Number of logic levels | **11** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 98 | 7.928 ns | 51 % |
| IC (routing) | 97 | 7.355 ns | 48 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 1 % |

The 10 slowest paths start at various multiplier bits (`b_r[8]`, `b_r[15]`, `b_r[23]`, `b_r[24]`) or at `a_r[23]`, and end in `p_r[125]`–`p_r[127]`.

**Interpretation.** The same structure as at 32 bits: a Booth encoder input → encoder and multiple select → 8 Wallace levels (34 → 23 → 16 → 11 → 8 → 6 → 4 → 3 → 2 rows) → final adder → top product bit, for 11 logic levels against 64 for the array. The final adder is now 128 bits long, and its carry chain is the growing part of the path: cell delay is 51 % of the data delay.

**Compared with 32-bit.** The clock period grew 1.51× (10.110 → 15.226 ns), more than the 1.34× of the previous step. The Wallace tree added only 2 levels (6 → 8), but the final adder doubled in length (64 → 128 bits), and its delay grows linearly. From this width on, the final adder rather than the tree limits the speed. Logic grew 3.65× (2,317 → 8,454).

**Compared with Architecture 3 (64-bit).** Fmax is **3.08× higher** (21.34 → 65.68 MHz), so latency is 67 % lower (93.7 → 30.5 ns), with 30 % fewer logic elements (12,021 → 8,454). Logic levels fell from 64 to 11. Across 8–64 bits, the tree's Fmax advantage over the array grew from +15 % to +208 %, and its logic saving from 0 % to 30 %.

**Compared with Architectures 1 and 2 (64-bit).** Latency is 92 % less than Architecture 1 (382.8 ns) and 86 % less than Architecture 2 (217.1 ns). Throughput is 65.7 multiplications/µs, against 2.6 and 4.6. The area × delay product is 257,847 LE·ns: 4.4× better than the array (1,126,368), but still 3.3–4.4× the sequential designs (78,857 and 59,268).

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

ModelSim transcript:

```
# WIDTH=64 ARCH=3 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

**Result: does not fit on the EP4CE22F17C6.** Analysis & Synthesis succeeded, but the Fitter failed.

#### Resources

| Resource | Needed | Available | Utilization |
|---|---|---|---|
| Total logic elements | 32,716 | 22,320 | **147 %** |
| Total registers | 514 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** `a_r` (128) + `b_r` (128) + `p_r` (256) + `v1` + `v2` (2) = **514**.

Fitter error:

```
Error (170011): Design contains 32970 blocks of type combinational node.  However, the device contains only 22320 blocks.
Error (171000): Can't fit design in device
```

Logic grew 3.87× from 64 bits (8,454 → 32,716). The design needs 67 % of the logic of the 128-bit array (48,777 LEs), but still about 1.5× the device.

**Structure check.** The synthesis log elaborates `wallace_tree` 11 times in a nested chain (`u_tree` plus 10 levels of `g_level.u_next`). The innermost instance is the 2-row end case with no carry-save adder, so the tree has **10 reduction levels** for the 66 Booth rows (66 → 44 → 30 → 20 → 14 → 10 → 7 → 5 → 4 → 3 → 2), as designed.

#### Timing

No timing results are available, because timing analysis requires a placed design.

**Rough estimate (not measured).** From 32 to 64 bits the clock period grew by 5.1 ns, mostly because the final adder grew by 64 bits. From 64 to 128 bits the final adder grows by 128 bits and the tree by 2 levels, which suggests:

| Metric | Estimated value |
|---|---|
| Clock period | ≈ 22–25 ns |
| Fmax | ≈ 40–45 MHz |
| Latency | ≈ 45–50 ns |

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns |

ModelSim transcript:

```
# WIDTH=128 ARCH=3 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

The design is functionally correct at 128 bits; it is simply too large for this device.

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Throughput (mult/µs) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|---|
| 8 | 160 | 34 | 0 | 0 | 192.94 | 2 | 10.4 | 192.9 | `b_r[4]` → `p_r[15]` | PASS (65,536 / 65,536) |
| 16 | 639 | 66 | 0 | 0 | 132.49 | 2 | 15.1 | 132.5 | `b_r[9]` → `p_r[31]` | PASS (2,012 / 2,012) |
| 32 | 2,317 | 130 | 0 | 0 | 98.91 | 2 | 20.2 | 98.9 | `b_r[7]` → `p_r[63]` | PASS (2,012 / 2,012) |
| 64 | 8,454 | 258 | 0 | 0 | 65.68 | 2 | 30.5 | 65.7 | `b_r[15]` → `p_r[127]` | PASS (2,012 / 2,012) |
| 128 | 32,716 (147 %) | 514 | 0 | 0 | **does not fit** (est. ≈ 40–45) | 2 | est. ≈ 45–50 | est. ≈ 40–45 | – | PASS (2,012 / 2,012) |

### Conclusions for the Radix-4 Booth + Wallace Tree Multiplier

**Logic grows with WIDTH², but with a smaller constant than the array.** Logic elements follow about 2 × WIDTH², against about 3 × WIDTH² for the array, growing 3.6–4.0× per doubling. Booth's halving of the row count gives a saving over the array that grows with width: 0 % at 8 bits, 9 % at 16, 21 % at 32, 30 % at 64, and 33 % at 128. The Booth partial-product generator is a steady 41–42 % of the core's logic, with the Wallace tree and final adder making up the rest. At 64 bits the design uses 38 % of the device; at 128 bits it needs 147 % and does not fit. No memory bits and **no embedded multipliers** were used at any width.

**The tree's depth grows logarithmically.** The hierarchy and synthesis log confirm the designed reduction at every width: 3, 5, 6, 8 and 10 Wallace levels for 6, 10, 18, 34 and 66 Booth rows. The number of logic levels on the critical path grew only from 6 to 11 between 8 and 64 bits, against 8 to 64 for the array. The slowest paths start at many different multiplier bits, because every Booth row passes through a similar depth of tree.

**At large widths, the final adder limits the speed.** The clock period grew 1.46×, 1.34× and 1.51× per doubling, against about 2× for the array. The final carry-propagate adder is 2 × WIDTH bits long and grows linearly, while the tree adds only about one or two levels per doubling. The rise to 1.51× from 32 to 64 bits, and the cell share of the delay rising from 41 % to 51 %, show the 128-bit final adder taking over as the limiting part. A faster final adder (for example a carry-select or prefix adder) would be the next improvement.

**Overall.** The fastest design that fits at 8–64 bits, in both latency and throughput, and better than the array in every respect except logic at 8 bits, where the two are equal. Its area × delay is still 3–4× worse than the sequential designs.

## Comparison of Architectures 1–4

**Latency (ns)**

| WIDTH | A1 Shift-and-add | A2 Radix-4 Booth | A3 CSA array | A4 Booth + Wallace |
|---|---|---|---|---|
| 8 | 25.8 | 21.1 | 12.0 | **10.4** |
| 16 | 56.2 | 40.8 | 24.3 | **15.1** |
| 32 | 144.0 | 82.3 | 47.4 | **20.2** |
| 64 | 382.8 | 217.1 | 93.7 | **30.5** |
| 128 | 1,202.0 | **674.5** | does not fit (est. ≈ 188) | does not fit (est. ≈ 45–50) |

**Throughput (multiplications/µs)**

| WIDTH | A1 | A2 | A3 | A4 |
|---|---|---|---|---|
| 8 | 38.7 | 47.4 | 167.1 | **192.9** |
| 16 | 17.8 | 24.5 | 82.5 | **132.5** |
| 32 | 6.9 | 12.2 | 42.2 | **98.9** |
| 64 | 2.6 | 4.6 | 21.3 | **65.7** |
| 128 | 0.83 | **1.48** | does not fit | does not fit |

**Logic elements**

| WIDTH | A1 | A2 | A3 | A4 |
|---|---|---|---|---|
| 8 | **36** | 47 | 160 | 160 |
| 16 | **60** | 85 | 700 | 639 |
| 32 | **109** | 150 | 2,951 | 2,317 |
| 64 | **206** | 273 | 12,021 | 8,454 |
| 128 | **399** | 535 | 48,777 (does not fit) | 32,716 (does not fit) |

**Area × delay (LE·ns, lower is better)**

| WIDTH | A1 | A2 | A3 | A4 |
|---|---|---|---|---|
| 8 | **929** | 992 | 1,920 | 1,664 |
| 16 | **3,372** | 3,468 | 17,010 | 9,649 |
| 32 | 15,696 | **12,345** | 139,877 | 46,803 |
| 64 | 78,857 | **59,268** | 1,126,368 | 257,847 |
| 128 | 479,598 | **360,858** | – | – |

**Findings**

- **Lowest latency and highest throughput:** Architecture 4 at every width that fits (8–64 bits). At 64 bits it is 86 % faster than Architecture 2 and 14× its throughput.
- **Lowest cost:** Architecture 1 at every width, with linear logic growth (about 3 LEs per bit).
- **Most efficient (area × delay):** Architecture 1 at 8 and 16 bits; Architecture 2 from 32 bits on.
- **At 128 bits on this device,** only the sequential designs fit, and Architecture 2 is the fastest of them.
- **The parallel designs trade WIDTH² logic for speed.** Between them, the Wallace tree beats the array at every width: logarithmic instead of linear depth, and about two-thirds of the logic at large widths.
- **What limits each design:** a single carry chain on the dedicated carry logic (A1, A2); WIDTH rows of LUT-based adders over general routing (A3); the Booth encoder plus about log(WIDTH) tree levels plus a 2 × WIDTH-bit final adder (A4).

---

## Architecture 5: Sequential Radix-4 Booth Multiplier

### 16-bit multiplication (`WIDTH = 16`)

### 32-bit multiplication (`WIDTH = 32`)

### 64-bit multiplication (`WIDTH = 64`)

### 128-bit multiplication (`WIDTH = 128`)

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 36 | 30 | 0 | 0 | 348.55 | 9 | 25.8 | `lo[0]` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 60 | 55 | 0 | 0 | 302.76 | 17 | 56.2 | `lo[0]` → `hi[15]` | PASS (2,012 / 2,012) |
| 32 | 150 | 107 | 0 | 0 | 218.77 | 18 | 82.3 | `lo[0]` → `hi[32]` | PASS (2,012 / 2,012) |
| 64 | 206 | 201 | 0 | 0 | 169.81 | 65 | 382.8 | `lo[0]` → `hi[63]` | PASS (2,012 / 2,012) |
| 128 | 399 | 394 | 0 | 0 | 107.32 | 129 | 1,202.0 | `lo[0]` → `hi[122]` | PASS (2,012 / 2,012) |

---

## Architecture 6: Sequential Radix-4 Booth Multiplier

### 16-bit multiplication (`WIDTH = 16`)

### 32-bit multiplication (`WIDTH = 32`)

### 64-bit multiplication (`WIDTH = 64`)

### 128-bit multiplication (`WIDTH = 128`)

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|
| 8 | 36 | 30 | 0 | 0 | 348.55 | 9 | 25.8 | `lo[0]` → `hi[7]` | PASS (65,536 / 65,536) |
| 16 | 60 | 55 | 0 | 0 | 302.76 | 17 | 56.2 | `lo[0]` → `hi[15]` | PASS (2,012 / 2,012) |
| 32 | 150 | 107 | 0 | 0 | 218.77 | 18 | 82.3 | `lo[0]` → `hi[32]` | PASS (2,012 / 2,012) |
| 64 | 206 | 201 | 0 | 0 | 169.81 | 65 | 382.8 | `lo[0]` → `hi[63]` | PASS (2,012 / 2,012) |
| 128 | 399 | 394 | 0 | 0 | 107.32 | 129 | 1,202.0 | `lo[0]` → `hi[122]` | PASS (2,012 / 2,012) |
