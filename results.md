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

## Architecture 5: Pipelined Radix-4 Booth + Wallace Tree Multiplier

`ARCH = 4` · files `mult_booth_wallace_pipe.v`, `wallace_tree_pipe.v`, `booth_r4_ppgen.v`, `csa.v`

The same datapath as Architecture 4, cut into pipeline stages with a register after every step:

| Stage | Contents |
|---|---|
| 1 | Input registers `a_r`, `b_r` |
| 2 | Booth partial-product generation → `rows_r` |
| 3 … L + 2 | One Wallace tree level per stage → `nxt_r` |
| L + 3 | Final carry-propagate adder → `p` |

L is the number of Wallace levels, so the latency is **L + 3 cycles** (6, 8, 9, 11 and 13 for 8–128 bits). A new multiplication can start every cycle, and each stage holds only a small part of the logic, so the clock can be much faster than in Architecture 4. `in_valid` is delayed through a matching shift register to give `out_valid`.

**Throughput per logic element** (multiplications/µs per LE) is shown from this architecture on, since area × latency does not reflect what pipelining is for.

### 8-bit multiplication (`WIDTH = 8`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 207 | 22,320 | < 1 % |
| Total registers | 200 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 32 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 207 (0) | 200 (0) |
| └ `mult_booth_wallace_pipe:g_pipe.u_core` | 207 (86) | 200 (86) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 68 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:u_tree` (level 1: 6 → 4 rows) | 114 (47) | 114 (47) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]`, `g_csa[1]` | 24, 17 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (level 2: 4 → 3 rows) | 67 (38) | 67 (38) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]` | 29 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (level 3: 3 → 2 rows) | 29 (29) | 29 (29) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]` | 27 | 0 |

Unlike Architectures 3 and 4, `int_mult_top` adds no registers here: the pipelined core has its own input and output registers.

**Register count check.** The code has 278 register bits: `a_r` + `b_r` (16), `rows_r` (6 rows × 16 = 96), tree-level registers (4, 3 and 2 rows × 16 = 64 + 48 + 32), `p` (16) and the valid shift register (6). Synthesis removed 78, leaving **200**, because many pipeline bits are constant or duplicated:

- **Constant bits.** Booth row *i* is shifted left by 2*i*, so its low 2*i* bits are always 0. The correction row has only a few bits that can be non-zero, and with unsigned inputs the top Booth digit is never negative, so its correction bit is always 0.
- **Duplicate bits.** Above the multiplicand's width, each row's bits are all copies of the same "negative" flag, so only one copy needs a register.

The tree levels show this directly: they hold 47, 38 and 29 registers, against 64, 48 and 32 in the code.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **323.73 MHz** |
| Restricted Fmax | 250.0 MHz (limited by the clock pin's maximum I/O toggle rate) |
| Critical path delay (clock period at Fmax) | 3.089 ns |
| Setup slack at the 5 ns target | +1.911 ns |
| Latency | 6 cycles (input → Booth → 3 tree levels → final adder) |
| **Latency (ns)** | **6 × 3.089 = 18.5 ns** |
| **Throughput** | **323.7 multiplications/µs** (one per cycle) |
| **Throughput per LE** | **1.56 multiplications/µs per LE** |

#### Critical path

| Item | Value |
|---|---|
| From | `mult_booth_wallace_pipe:g_pipe.u_core\|b_r[2]` |
| To | `mult_booth_wallace_pipe:g_pipe.u_core\|rows_r[21]` |
| Data delay | 3.021 ns |
| Clock skew | −0.063 ns |
| Number of logic levels | 2 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 4 | 0.779 ns | 26 % |
| IC (routing) | 3 | 2.043 ns | **68 %** |
| uTco (register clock-to-output) | 1 | 0.199 ns | 7 % |

Among the 10 slowest paths, 7 are in the **Booth stage** (`a_r` / `b_r` → `rows_r`) and 3 are in the **final-adder stage** (last tree register `nxt_r` → `p[14]`, `p[15]`; data delay up to 2.593 ns). None are in the individual Wallace levels.

**Interpretation.** Pipelining moved the critical path from the whole multiplier to its slowest single stage, the Booth partial-product generator. That stage has only 2 logic levels, but routing is 68 % of its delay: each multiplier bit drives the encoder and select logic of a whole Booth row, so it has a large fan-out and long wires. The final-adder stage is close behind, and the carry-save tree levels are the fastest stages. Balancing the stages, for example by duplicating the high-fan-out multiplier registers, would be the next way to raise Fmax.

**Compared with Architecture 4 (8-bit).** Fmax is **1.68× higher** (192.94 → 323.73 MHz), so throughput is also 1.68× higher (192.9 → 323.7 multiplications/µs). Latency got worse, from 10.4 ns to 18.5 ns: there are 3× the cycles at 1.68× the clock speed. The price is 29 % more logic elements (160 → 207) and 5.9× the registers (34 → 200).

**Compared with Architectures 1–3 (8-bit).** Latency (18.5 ns) is still lower than both sequential designs (25.8 and 21.1 ns), but higher than the non-pipelined parallel designs (12.0 and 10.4 ns). Throughput is the highest of all five designs. Throughput per LE is also the best: 1.56, against 1.08 (A1), 1.01 (A2), 1.04 (A3) and 1.21 (A4). Pipelining adds speed at a lower logic cost than adding more logic. On this board, the 250 MHz clock-pin limit would cap the 8-bit design's real throughput at 250 multiplications/µs.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 6 cycles |
| Simulated time | 873,715 ns |

The simulated time is 40 ns (4 clock cycles) longer than for Architectures 3 and 4 at 8 bits (873,675 ns). That matches the 4 extra cycles of latency, with the same one-per-cycle throughput.

ModelSim transcript:

```
# WIDTH=8 ARCH=4 : 65536 tests, 0 errors, latency=6 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 772 | 22,320 | 3 % |
| Total registers | 676 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 64 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 772 (0) | 676 (0) |
| └ `mult_booth_wallace_pipe:g_pipe.u_core` | 772 (231) | 676 (232) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 264 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:u_tree` (level 1: 10 → 7 rows) | 451 (126) | 444 (129) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]` … `g_csa[2]` | 40, 40, 35 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (level 2: 7 → 5 rows) | 325 (103) | 315 (103) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `csa:g_level.g_csa[0]`, `g_csa[1]` | 50, 39 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (levels 3–5) | 222 (85) | 212 (86) |

**Register count check.** The code has 1,064 register bits: `a_r` + `b_r` (32), `rows_r` (10 rows × 32 = 320), tree-level registers (7, 5, 4, 3 and 2 rows × 32 = 672), `p` (32) and the valid shift register (8). Synthesis removed 388 constant or duplicated bits, as at 8 bits (see the 8-bit note), leaving **676**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **286.86 MHz** |
| Restricted Fmax | 250.0 MHz (limited by the clock pin's maximum I/O toggle rate) |
| Critical path delay (clock period at Fmax) | 3.486 ns |
| Setup slack at the 5 ns target | +1.514 ns |
| Latency | 8 cycles (input → Booth → 5 tree levels → final adder) |
| **Latency (ns)** | **8 × 3.486 = 27.9 ns** |
| **Throughput** | **286.9 multiplications/µs** (one per cycle) |
| **Throughput per LE** | **0.37 multiplications/µs per LE** |

#### Critical path

| Item | Value |
|---|---|
| From | `...g_level.u_next\|g_level.nxt_r[5]` (last tree-level register) |
| To | `mult_booth_wallace_pipe:g_pipe.u_core\|p[31]` |
| Data delay | 3.420 ns |
| Clock skew | −0.061 ns |
| Number of logic levels | 1 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 29 | 2.284 ns | 67 % |
| IC (routing) | 28 | 0.937 ns | 27 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 6 % |

Among the 10 slowest paths, 7 are in the **final-adder stage** (`nxt_r` → `p[29]`–`p[31]`) and 3 are in the **Booth stage** (`b_r[7]` → `rows_r[139]`–`rows_r[144]`).

**Interpretation.** The critical stage moved from the Booth generator (at 8 bits) to the final adder, which is now 32 bits long; its carry chain makes up 67 % of the path. The Booth stage is almost exactly as slow: its slowest path has a slack of 1.527 ns, against 1.514 ns. The pipeline is therefore well balanced at this width, and raising Fmax further would require splitting both stages.

**Compared with 8-bit.** Fmax fell only 11 % (323.73 → 286.86 MHz), while latency rose from 6 to 8 cycles (18.5 → 27.9 ns).

**Compared with Architecture 4 (16-bit).** Fmax is **2.17× higher** (132.49 → 286.86 MHz; 1.68× at 8 bits), and so is throughput (132.5 → 286.9 multiplications/µs). Latency rose 85 % (15.1 → 27.9 ns). The cost is 21 % more logic elements (639 → 772) and 10.2× the registers (66 → 676).

**Compared with Architectures 1–3 (16-bit).** Latency (27.9 ns) is still lower than both sequential designs (56.2 and 40.8 ns). Throughput is the highest of all designs, and so is throughput per LE: 0.37, against 0.30 (A1), 0.29 (A2), 0.12 (A3) and 0.21 (A4).

**Note: automatic shift-register replacement.** With Quartus's default setting (**Auto Shift Register Replacement = On**), synthesis found a chain of pipeline registers carrying a passed-through Wallace row unchanged across several stages, and replaced it with a RAM-based shift register (`altshift_taps`, 20 memory bits in 1 M9K block). The RAM became the critical path, because of its slower clock-to-output (0.255 ns against 0.199 ns) and a larger clock skew (−0.345 ns against about −0.06 ns). Turning the feature off (`set_global_assignment -name AUTO_SHIFT_REGISTER_RECOGNITION OFF`) removed the RAM and raised Fmax by 7 %, for 37 more logic elements and 39 more registers. The results above use the setting **Off**.

| 16-bit | Replacement On (default) | Replacement Off (used) |
|---|---|---|
| Logic elements | 735 | 772 |
| Registers | 637 | 676 |
| Memory bits | 20 (1 M9K) | 0 |
| Fmax | 267.67 MHz | **286.86 MHz** |
| Critical path | RAM block → `p[30]` (skew −0.345 ns) | `nxt_r[5]` → `p[31]` (skew −0.061 ns) |
| Latency | 29.9 ns | **27.9 ns** |

At 8 bits no row was passed through more than one level, so there was no register chain to replace and the setting has no effect.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 8 cycles |
| Simulated time | 27,035 ns |

The simulated time is 60 ns (6 cycles) longer than for Architectures 3 and 4 at 16 bits (26,975 ns), matching the 6 extra cycles of latency.

ModelSim transcript:

```
# WIDTH=16 ARCH=4 : 2012 tests, 0 errors, latency=8 cycles -> PASS
```

### 32-bit multiplication (`WIDTH = 32`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 2,739 | 22,320 | 12 % |
| Total registers | 2,281 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 2,739 (0) | 2,281 (0) |
| └ `mult_booth_wallace_pipe:g_pipe.u_core` | 2,739 (716) | 2,281 (713) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 1,040 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:u_tree` (level 1: 18 → 12 rows, 6 CSAs) | 1,591 (451) | 1,568 (451) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (level 2: 12 → 8 rows, 4 CSAs) | 1,140 (331) | 1,117 (336) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (levels 3–6) | 807 (275) | 781 (278) |

**Register count check.** The code has 3,529 register bits: `a_r` + `b_r` (64), `rows_r` (18 rows × 64 = 1,152), tree-level registers (12, 8, 6, 4, 3 and 2 rows × 64 = 2,240), `p` (64) and the valid shift register (9). Synthesis removed 1,248 constant or duplicated bits (see the 8-bit note), leaving **2,281**.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **197.78 MHz** |
| Restricted Fmax | 197.78 MHz (below the 250 MHz clock-pin limit, so limited by the logic) |
| Critical path delay (clock period at Fmax) | 5.056 ns |
| Setup slack at the 5 ns target | −0.056 ns (target missed by 56 ps) |
| Latency | 9 cycles (input → Booth → 6 tree levels → final adder) |
| **Latency (ns)** | **9 × 5.056 = 45.5 ns** |
| **Throughput** | **197.8 multiplications/µs** (one per cycle) |
| **Throughput per LE** | **0.072 multiplications/µs per LE** |

#### Critical path

| Item | Value |
|---|---|
| From | `...g_level.u_next\|g_level.nxt_r[66]` (last tree-level register) |
| To | `mult_booth_wallace_pipe:g_pipe.u_core\|p[63]` |
| Data delay | 4.993 ns |
| Clock skew | −0.058 ns |
| Number of logic levels | 1 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 64 | 4.414 ns | **88 %** |
| IC (routing) | 63 | 0.380 ns | 8 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 4 % |

All 10 slowest paths are in the **final-adder stage**: last tree-level registers (`nxt_r`) → `p[63]`. The Booth stage no longer appears.

**Interpretation.** The final adder is now 64 bits long and is clearly the slowest stage. Its path is a single logic level, almost entirely the dedicated carry chain (88 % cell delay, only 8 % routing). Every other stage holds only one carry-save level or the Booth generator and is much faster, so the pipeline is no longer balanced. The next improvement would be to split the final adder across two pipeline stages, for example adding the lower and upper halves in successive cycles.

**Compared with 16-bit.** Fmax fell 31 % (286.86 → 197.78 MHz), much more than the 11 % from 8 to 16 bits, because the final adder doubled in length (32 → 64 bits) and now sets the clock period alone.

**Compared with Architecture 4 (32-bit).** Fmax is **2.00× higher** (98.91 → 197.78 MHz), and so is throughput (98.9 → 197.8 multiplications/µs). Latency more than doubled (20.2 → 45.5 ns). The cost is 18 % more logic elements (2,317 → 2,739) and 17.5× the registers (130 → 2,281).

**Compared with Architectures 1–3 (32-bit).** Latency (45.5 ns) is still lower than both sequential designs (144.0 and 82.3 ns), and throughput is the highest of all designs. But throughput per LE is now slightly lower than Architecture 2's:

| 32-bit | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| Throughput per LE | 0.064 | **0.081** | 0.014 | 0.043 | 0.072 |

A5's logic grows with WIDTH², while A2's grows linearly. From 32 bits on, the cheap sequential Booth design gives slightly more throughput per logic element, although A5 gives 16× its absolute throughput.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 9 cycles |
| Simulated time | 27,045 ns |

The simulated time is 70 ns (7 cycles) longer than for Architectures 3 and 4 at 32 bits (26,975 ns), matching the 7 extra cycles of latency.

ModelSim transcript:

```
# WIDTH=32 ARCH=4 : 2012 tests, 0 errors, latency=9 cycles -> PASS
```

### 64-bit multiplication (`WIDTH = 64`)

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 10,031 | 22,320 | **45 %** |
| Total registers | 8,082 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 10,031 (0) | 8,082 (0) |
| └ `mult_booth_wallace_pipe:g_pipe.u_core` | 10,031 (1,453) | 8,082 (2,443) |
| &nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 4,128 | 0 |
| &nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:u_tree` (level 1: 34 → 23 rows, 11 CSAs of 131–136 cells) | 5,666 (1,543) | 5,639 (1,545) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree_pipe:g_level.u_next` (levels 2–8) | 4,126 (1,120) | 4,094 (1,123) |

**Register count check.** The code has 13,963 register bits: `a_r` + `b_r` (128), `rows_r` (34 rows × 128 = 4,352), tree-level registers (23, 16, 11, 8, 6, 4, 3 and 2 rows × 128 = 9,344), `p` (128) and the valid shift register (11). Synthesis removed 5,881 constant or duplicated bits (see the 8-bit note), leaving **8,082**. Registers are now 81 % of the logic-element count: many logic elements are used mainly to hold pipeline registers.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **117.84 MHz** |
| Restricted Fmax | 117.84 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 8.486 ns |
| Setup slack at the 5 ns target | −3.486 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 11 cycles (input → Booth → 8 tree levels → final adder) |
| **Latency (ns)** | **11 × 8.486 = 93.3 ns** |
| **Throughput** | **117.8 multiplications/µs** (one per cycle) |
| **Throughput per LE** | **0.012 multiplications/µs per LE** |

#### Critical path

| Item | Value |
|---|---|
| From | `...g_level.u_next\|g_level.nxt_r[2]` (last tree-level register) |
| To | `mult_booth_wallace_pipe:g_pipe.u_core\|p[127]` |
| Data delay | 8.749 ns |
| Clock skew | +0.268 ns |
| Number of logic levels | 1 |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 128 | 8.126 ns | **93 %** |
| IC (routing) | 127 | 0.424 ns | 5 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 2 % |

All 10 slowest paths are in the **final-adder stage**: last tree-level registers (`nxt_r`) → `p[123]`–`p[127]`.

**Interpretation.** The final adder is now 128 bits long, and its carry chain alone sets the clock period: 93 % of the path is carry-chain cell delay, about 63 ps per bit. All other stages are far faster.

**Compared with 32-bit.** Fmax fell 40 % (197.78 → 117.84 MHz) as the final adder doubled in length (64 → 128 bits). Logic grew 3.66× (2,739 → 10,031) and registers 3.54× (2,281 → 8,082).

**Compared with Architecture 4 (64-bit).** Fmax is **1.79× higher** (65.68 → 117.84 MHz), and so is throughput (65.7 → 117.8 multiplications/µs). Latency tripled (30.5 → 93.3 ns). The cost is 19 % more logic elements (8,454 → 10,031) and 31× the registers (258 → 8,082). The pipelining gain fell from 2.17× at 16 bits to 2.00× at 32 and 1.79× at 64, because the final adder, which is never split, is a growing share of Architecture 4's path: about 56 % of its 15.226 ns at 64 bits.

**Compared with Architectures 1–3 (64-bit).** Latency (93.3 ns) is lower than both sequential designs (382.8 and 217.1 ns) and almost equal to the array's (93.7 ns), with 5.5× the array's throughput. Throughput is the highest of all designs. Throughput per LE, however, has fallen to third:

| 64-bit | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| Throughput per LE | 0.013 | **0.017** | 0.002 | 0.008 | 0.012 |

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 11 cycles |
| Simulated time | 27,065 ns |

The simulated time is 90 ns (9 cycles) longer than for Architectures 3 and 4 at 64 bits (26,975 ns), matching the 9 extra cycles of latency.

ModelSim transcript:

```
# WIDTH=64 ARCH=4 : 2012 tests, 0 errors, latency=11 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

**Result: does not fit on the EP4CE22F17C6.** Analysis & Synthesis succeeded, but the Fitter failed.

#### Resources

| Resource | Needed | Available | Utilization |
|---|---|---|---|
| Total logic elements | 38,154 | 22,320 | **171 %** |
| Total registers | 30,089 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

**Register count check.** The code has 53,005 register bits: `a_r` + `b_r` (256), `rows_r` (66 rows × 256 = 16,896), tree-level registers (44, 30, 20, 14, 10, 7, 5, 4, 3 and 2 rows × 256 = 35,584), `p` (256) and the valid shift register (13). Synthesis removed 22,916 constant or duplicated bits (see the 8-bit note), leaving **30,089**.

Fitter error:

```
Error (170011): Design contains 36175 blocks of type combinational node.  However, the device contains only 22320 blocks.
Error (171000): Can't fit design in device
```

Logic grew 3.80× from 64 bits (10,031 → 38,154) and registers 3.72× (8,082 → 30,089). The design needs 17 % more logic elements than the non-pipelined Architecture 4 at 128 bits (32,716).

#### Timing

No timing results are available, because timing analysis requires a placed design.

**Rough estimate (not measured).** From 32 bits on, the clock period has been set by the final adder alone, at about 63–69 ps per bit. At 128 bits that adder is 256 bits long, which suggests:

| Metric | Estimated value |
|---|---|
| Clock period | ≈ 17 ns |
| Fmax | ≈ 55–60 MHz |
| Latency | ≈ 13 × 17 = 215–235 ns |
| Throughput | ≈ 55–60 multiplications/µs |

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 13 cycles |
| Simulated time | 27,085 ns |

The simulated time is 110 ns (11 cycles) longer than for Architectures 3 and 4 at 128 bits (26,975 ns), matching the 11 extra cycles of latency.

ModelSim transcript:

```
# WIDTH=128 ARCH=4 : 2012 tests, 0 errors, latency=13 cycles -> PASS
```

The design is functionally correct at 128 bits; it is simply too large for this device.

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Throughput (mult/µs) | Throughput per LE | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 8 | 207 | 200 | 0 | 0 | 323.73 | 6 | 18.5 | 323.7 | 1.56 | `b_r[2]` → `rows_r[21]` (Booth stage) | PASS (65,536 / 65,536) |
| 16 | 772 | 676 | 0 | 0 | 286.86 | 8 | 27.9 | 286.9 | 0.37 | `nxt_r[5]` → `p[31]` (final-adder stage) | PASS (2,012 / 2,012) |
| 32 | 2,739 | 2,281 | 0 | 0 | 197.78 | 9 | 45.5 | 197.8 | 0.072 | `nxt_r[66]` → `p[63]` (final-adder stage) | PASS (2,012 / 2,012) |
| 64 | 10,031 | 8,082 | 0 | 0 | 117.84 | 11 | 93.3 | 117.8 | 0.012 | `nxt_r[2]` → `p[127]` (final-adder stage) | PASS (2,012 / 2,012) |
| 128 | 38,154 (171 %) | 30,089 | 0 | 0 | **does not fit** (est. ≈ 55–60) | 13 | est. ≈ 215–235 | est. ≈ 55–60 | – | – | PASS (2,012 / 2,012) |

### Conclusions for the Pipelined Booth + Wallace Tree Multiplier

**Pipelining roughly doubles the clock frequency, and with it the throughput.** Fmax was 1.68×, 2.17×, 2.00× and 1.79× that of Architecture 4 at 8, 16, 32 and 64 bits, and throughput rose by the same factors, since both designs accept a new multiplication every cycle. This gives the highest throughput of all designs at every width that fits: 323.7 multiplications/µs at 8 bits, and still 117.8 at 64 bits.

**Latency is the price.** Latency is L + 3 cycles (6, 8, 9, 11 and 13), so it is 1.8–3.1× that of Architecture 4 in nanoseconds. It still beats both sequential designs at every width.

**The critical stage moves from the Booth generator to the final adder.** At 8 bits the slowest stage was the Booth generator, limited by the routing of its high-fan-out multiplier bits (68 % routing). At 16 bits the Booth and final-adder stages were almost exactly balanced (slack 1.527 ns against 1.514 ns). From 32 bits on, the final adder alone sets the clock: one logic level that is almost entirely carry chain (88 % at 32 bits, 93 % at 64 bits). The adder is never split, which is why the pipelining gain fell from 2.17× to 1.79×. **Splitting the final adder across two or more stages** would be the next improvement.

**Registers dominate the cost at large widths.** Pipeline registers grow with WIDTH², like the logic: 200 at 8 bits to 8,082 at 64 bits, and 81 % of the logic-element count at 64 bits. Synthesis removed 28–43 % of the coded register bits as constant or duplicated (shifted-away low bits of the Booth rows, and repeated sign bits). Logic elements are 1.2–1.3× those of Architecture 4.

**Throughput per LE crosses over at 32 bits.** It is the best of all designs at 8 and 16 bits (1.56 and 0.37), but from 32 bits on the sequential Booth design (Architecture 2), with linear logic growth, gives more throughput per logic element.

**Synthesis setting.** With Quartus's default Auto Shift Register Replacement, chains of pipeline registers carrying passed-through Wallace rows were mapped to a RAM block (`altshift_taps`). At 16 bits this cost about 7 % of Fmax, because of the RAM's slower clock-to-output and larger clock skew. The feature was turned off for these measurements (see the 16-bit note).

**Overall.** The best choice when **throughput** matters most. Latency is higher than Architecture 4's, and at 128 bits it does not fit on this device.

## Comparison of Architectures 1–5

**Latency (ns)**

| WIDTH | A1 Shift-and-add | A2 Radix-4 Booth | A3 CSA array | A4 Booth + Wallace | A5 Pipelined B + W |
|---|---|---|---|---|---|
| 8 | 25.8 | 21.1 | 12.0 | **10.4** | 18.5 |
| 16 | 56.2 | 40.8 | 24.3 | **15.1** | 27.9 |
| 32 | 144.0 | 82.3 | 47.4 | **20.2** | 45.5 |
| 64 | 382.8 | 217.1 | 93.7 | **30.5** | 93.3 |
| 128 | 1,202.0 | **674.5** | does not fit (est. ≈ 188) | does not fit (est. ≈ 45–50) | does not fit (est. ≈ 215–235) |

**Throughput (multiplications/µs)**

| WIDTH | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| 8 | 38.7 | 47.4 | 167.1 | 192.9 | **323.7** |
| 16 | 17.8 | 24.5 | 82.5 | 132.5 | **286.9** |
| 32 | 6.9 | 12.2 | 42.2 | 98.9 | **197.8** |
| 64 | 2.6 | 4.6 | 21.3 | 65.7 | **117.8** |
| 128 | 0.83 | **1.48** | does not fit | does not fit | does not fit |

**Logic elements**

| WIDTH | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| 8 | **36** | 47 | 160 | 160 | 207 |
| 16 | **60** | 85 | 700 | 639 | 772 |
| 32 | **109** | 150 | 2,951 | 2,317 | 2,739 |
| 64 | **206** | 273 | 12,021 | 8,454 | 10,031 |
| 128 | **399** | 535 | 48,777 (does not fit) | 32,716 (does not fit) | 38,154 (does not fit) |

**Registers**

| WIDTH | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| 8 | **30** | 33 | 34 | 34 | 200 |
| 16 | **55** | 58 | 66 | 66 | 676 |
| 32 | **104** | 107 | 130 | 130 | 2,281 |
| 64 | **201** | 204 | 258 | 258 | 8,082 |
| 128 | **394** | 397 | 514 | 514 | 30,089 |

**Area × latency (LE·ns, lower is better)**

| WIDTH | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| 8 | **929** | 992 | 1,920 | 1,664 | 3,830 |
| 16 | **3,372** | 3,468 | 17,010 | 9,649 | 21,539 |
| 32 | 15,696 | **12,345** | 139,877 | 46,803 | 124,625 |
| 64 | 78,857 | **59,268** | 1,126,368 | 257,847 | 935,892 |
| 128 | 479,598 | **360,858** | – | – | – |

**Throughput per LE (multiplications/µs per LE, higher is better)**

| WIDTH | A1 | A2 | A3 | A4 | A5 |
|---|---|---|---|---|---|
| 8 | 1.08 | 1.01 | 1.04 | 1.21 | **1.56** |
| 16 | 0.30 | 0.29 | 0.12 | 0.21 | **0.37** |
| 32 | 0.064 | **0.081** | 0.014 | 0.043 | 0.072 |
| 64 | 0.013 | **0.017** | 0.002 | 0.008 | 0.012 |
| 128 | 0.0021 | **0.0028** | – | – | – |

**Findings**

- **Lowest latency:** Architecture 4 at every width that fits (8–64 bits).
- **Highest throughput:** Architecture 5 at every width that fits (8–64 bits).
- **Lowest cost:** Architecture 1 at every width, with linear growth in logic and registers.
- **Most efficient by area × latency:** Architecture 1 at 8 and 16 bits; Architecture 2 from 32 bits on.
- **Most efficient by throughput per LE:** Architecture 5 at 8 and 16 bits; Architecture 2 from 32 bits on.
- **At 128 bits on this device,** only the sequential designs fit, and Architecture 2 is the faster of the two.
- **What limits each design's clock:** one carry chain on the dedicated carry logic (A1, A2); WIDTH rows of LUT-based adders over general routing (A3); the Booth encoder plus about log(WIDTH) tree levels plus a 2 × WIDTH-bit final adder (A4); the slowest pipeline stage, which is the final adder from 32 bits on (A5).

**Choosing an architecture**

| Goal | 8–16 bits | 32–64 bits | 128 bits (this device) |
|---|---|---|---|
| Lowest latency | A4 | A4 | A2 |
| Highest throughput | A5 | A5 | A2 |
| Lowest logic cost | A1 | A1 | A1 |
| Best balance | A1 | A2 | A2 |

---

## Architecture 6: Karatsuba Multiplier (recursive decomposition, combinational)

`ARCH = 5` · `BASE = 16` · files `mult_karatsuba.v`, plus the Architecture 4 files for the leaf multipliers

A divide-and-conquer multiplier. Each operand is split into a high and a low half, a = a1·2ᴴ + a0 and b = b1·2ᴴ + b0. The product is then built from **three** half-size multiplications instead of four:

- z2 = a1 · b1
- z0 = a0 · b0
- z1 = (a1 + a0)(b1 + b0) − z2 − z0
- a·b = z2·2²ᴴ + z1·2ᴴ + z0

The module calls itself on each half until the operands are narrower than 2 × BASE = 32 bits. These smallest **leaf** multiplications use the Booth + Wallace multiplier (Architecture 4). Like Architectures 3 and 4, the core is combinational: `int_mult_top` registers its inputs and output, the latency is 2 cycles, and a new multiplication can start every cycle.

| WIDTH | Recursion levels | Leaf multipliers |
|---|---|---|
| 8 | 0 | 1 × 8-bit (identical to Architecture 4) |
| 16 | 0 | 1 × 16-bit (identical to Architecture 4) |
| 32 | 1 | 3 (16, 16 and 17 bits) |
| 64 | 2 | 9 |
| 128 | 3 | 27 |

The saving in multiplier logic is 3/4 per level (about 56 % of Architecture 4's multiplier logic remains at 64 bits, and about 42 % at 128 bits). It is offset by the extra pre-adders (a1 + a0, b1 + b0), the two subtractions for z1, and the final shifted additions at every level, all of which also lengthen the critical path.

### 8-bit multiplication (`WIDTH = 8`)

**Identical to Architecture 4.** At 8 bits, WIDTH < 2 × BASE, so the Karatsuba module performs no split and passes the operands to a single Booth + Wallace leaf multiplier. Quartus produced exactly the same circuit as Architecture 4, and every result matches.

| Metric | Architecture 6 | Architecture 4 |
|---|---|---|
| Total logic elements | 160 | 160 |
| Total registers | 34 | 34 |
| Total memory bits | 0 | 0 |
| Embedded multiplier 9-bit elements | **0** | 0 |
| **Fmax** | **192.94 MHz** | 192.94 MHz |
| Latency | 2 cycles, **10.4 ns** | 2 cycles, 10.4 ns |
| Throughput | **192.9 multiplications/µs** | 192.9 multiplications/µs |
| Critical path | `g_comb.b_r[4]` → `g_comb.p_r[15]` | same |
| Data delay | 5.469 ns (skew +0.291 ns, 6 logic levels) | same |
| Delay split | Cell 2.545 ns (47 %), IC 2.725 ns (50 %), uTco 0.199 ns (4 %) | same |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 160 (34) | 34 (34) |
| └ `mult_karatsuba:g_comb.g_kara.u_core` | 143 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `mult_booth_wallace:g_leaf.u_leaf` | 143 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 57 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree:u_tree` (3 levels: 19 + 13, 25, 29) | 86 | 0 |

The `mult_karatsuba` level contains only the leaf (`g_leaf`): no pre-adders, subtractors or recombination logic, confirming that no split took place.

#### Functional simulation

| Item | Value |
|---|---|
| Test type | Exhaustive: all 65,536 input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 873,675 ns (same as Architecture 4) |

ModelSim transcript:

```
# WIDTH=8 ARCH=5 : 65536 tests, 0 errors, latency=2 cycles -> PASS
```

### 16-bit multiplication (`WIDTH = 16`)

**Identical to Architecture 4.** At 16 bits, WIDTH < 2 × BASE, so no split takes place and a single Booth + Wallace leaf does the whole multiplication.

| Metric | Architecture 6 | Architecture 4 |
|---|---|---|
| Total logic elements | 639 | 639 |
| Total registers | 66 | 66 |
| Total memory bits | 0 | 0 |
| Embedded multiplier 9-bit elements | **0** | 0 |
| **Fmax** | **132.49 MHz** | 132.49 MHz |
| Latency | 2 cycles, **15.1 ns** | 2 cycles, 15.1 ns |
| Throughput | **132.5 multiplications/µs** | 132.5 multiplications/µs |
| Critical path | `g_comb.b_r[9]` → `g_comb.p_r[31]` | same |
| Data delay | 7.825 ns (skew +0.282 ns, 7 logic levels) | same |
| Delay split | Cell 3.241 ns (41 %), IC 4.385 ns (56 %), uTco 0.199 ns (3 %) | same |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 639 (65) | 66 (66) |
| └ `mult_karatsuba:g_comb.g_kara.u_core` | 603 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `mult_booth_wallace:g_leaf.u_leaf` | 603 (0) | 0 (0) |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp` | 248 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `wallace_tree:u_tree` (5 levels: 34 + 40 + 31, 43 + 38, 47, 43, 79) | 355 | 0 |

#### Functional simulation

| Item | Value |
|---|---|
| Test type | 12 directed corner cases + 2,000 random input pairs |
| Result | **PASS** |
| Errors | 0 |
| Measured latency | 2 cycles |
| Simulated time | 26,975 ns (same as Architecture 4) |

ModelSim transcript:

```
# WIDTH=16 ARCH=5 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 32-bit multiplication (`WIDTH = 32`)

**First recursion level: one split into three leaf multipliers.**

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 2,126 | 22,320 | 10 % |
| Total registers | 130 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 128 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 2,126 (81) | 130 (130) |
| └ `mult_karatsuba:g_comb.g_kara.u_core` | 2,076 (**137**) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `mult_karatsuba:g_split.u_z0` (a0 × b0, 16 × 16) | 621 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `mult_booth_wallace:g_leaf.u_leaf` | 621 (31) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp`, `wallace_tree:u_tree` | 238, 352 | 0 |
| &nbsp;&nbsp;&nbsp;└ `mult_karatsuba:g_split.u_z2` (a1 × b1, 16 × 16) | 621 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `mult_booth_wallace:g_leaf.u_leaf` | 621 (31) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp`, `wallace_tree:u_tree` | 238, 352 | 0 |
| &nbsp;&nbsp;&nbsp;└ `mult_karatsuba:g_split.u_zm` ((a1 + a0) × (b1 + b0), 17 × 17) | 697 | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `mult_booth_wallace:g_leaf.u_leaf` | 697 (33) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `booth_r4_ppgen:u_pp`, `wallace_tree:u_tree` | 264, 400 | 0 |

**Register count check.** All 130 registers are in `int_mult_top`: `a_r` (32) + `b_r` (32) + `p_r` (64) + `v1` + `v2` (2). The core has no registers.

**Structure check.** The three leaf multipliers make up 1,939 of the core's 2,076 logic cells (93 %). Karatsuba's own logic (the pre-adders a1 + a0 and b1 + b0, the subtractions for z1, and the recombination) needs only 137 cells. In the recombination a·b = z2·2³² + z1·2¹⁶ + z0, the terms z2·2³² and z0 do not overlap (z0 is 32 bits wide), so they are simply placed side by side and only z1 needs an adder. Each leaf's final adder now appears in the leaf's own logic count (31 and 33 cells), because its output feeds further logic rather than a register.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **59.27 MHz** |
| Restricted Fmax | 59.27 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 16.872 ns |
| Setup slack at the 5 ns target | −11.872 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 16.872 = 33.7 ns** |
| **Throughput** | **59.3 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[2]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[62]` (output register in `int_mult_top`) |
| Data delay | 17.141 ns |
| Clock skew | +0.274 ns |
| Number of logic levels | **13** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 47 | 8.396 ns | 49 % |
| IC (routing) | 46 | 8.546 ns | 50 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 1 % |

All 10 slowest paths start at `b_r[2]` and end in `p_r[62]` or `p_r[63]`.

**Interpretation.** `b_r[2]` belongs to the low half b0. The path goes through the pre-adder b1 + b0 (a 17-bit carry chain), into the 17 × 17 leaf multiplier (`u_zm`), through the two subtractions z1 = zm − z2 − z0, and through the final addition of z1 into the top product bits. That is 13 logic levels, against 9 for Architecture 4. A 16-bit Booth + Wallace leaf on its own has a clock period of about 7.5 ns, so roughly 9.3 ns of this path is the extra adders Karatsuba puts in series around the leaf. These are all carry-propagate adders, exactly the kind of adder the Wallace tree was designed to keep off the critical path.

**Compared with Architecture 4 (32-bit).** Karatsuba uses **8 % fewer logic elements** (2,317 → 2,126), but Fmax is 40 % lower (98.91 → 59.27 MHz), so latency is 67 % higher (20.2 → 33.7 ns). Its area × latency (71,646 LE·ns) is 53 % worse than Architecture 4's (46,803). With one level of recursion, the saving of one multiplication in four is mostly offset by the extra adders, and the speed cost is large.

**Compared with Architectures 1–3 and 5 (32-bit).** Latency (33.7 ns) is lower than the sequential designs (144.0 and 82.3 ns) and the array (47.4 ns), and similar to the pipelined design (45.5 ns). It uses less logic than the array (2,951) and the pipelined design (2,739).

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
# WIDTH=32 ARCH=5 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 64-bit multiplication (`WIDTH = 64`)

**Two recursion levels: 9 leaf multipliers.**

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 6,901 | 22,320 | 31 % |
| Total registers | 258 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 256 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 6,901 (171) | 258 (258) |
| └ `mult_karatsuba:g_comb.g_kara.u_core` (64 × 64) | 6,794 (**265**) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `u_z0` (32 × 32) | 2,125 (**185**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ leaves `u_z0`, `u_z2`, `u_zm` (16 × 16, 16 × 16, 17 × 17) | 622, 621, 697 | 0 |
| &nbsp;&nbsp;&nbsp;└ `u_z2` (32 × 32) | 2,093 (**185**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ leaves `u_z0`, `u_z2`, `u_zm` (16 × 16, 16 × 16, 17 × 17) | 621, 621, 666 | 0 |
| &nbsp;&nbsp;&nbsp;└ `u_zm` (33 × 33) | 2,311 (**195**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ leaves `u_z0`, `u_z2`, `u_zm` (16 × 16, 17 × 17, 18 × 18) | 621, 674, 821 | 0 |

**Register count check.** All 258 registers are in `int_mult_top`: `a_r` (64) + `b_r` (64) + `p_r` (128) + `v1` + `v2` (2). The core has no registers.

**Structure check.** The 64-bit multiplication is split into three 32/33-bit Karatsuba multiplications, each of which is split again into three 16–18-bit Booth + Wallace leaves. The 33 × 33 block (`u_zm`) splits unevenly (16 + 17 bits), so its leaves are 16, 17 and 18 bits wide. The nine leaves total 5,964 logic cells (88 % of the core); the Karatsuba adders at both levels total 830 cells (12 %: 265 at the top level and 185, 185 and 195 in the three 32/33-bit blocks), up from 7 % at 32 bits.

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **37.47 MHz** |
| Restricted Fmax | 37.47 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 26.691 ns |
| Setup slack at the 5 ns target | −21.691 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 26.691 = 53.4 ns** |
| **Throughput** | **37.5 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.b_r[33]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[127]` (output register in `int_mult_top`) |
| Data delay | 26.953 ns |
| Clock skew | +0.267 ns |
| Number of logic levels | **18** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 103 | 15.441 ns | 57 % |
| IC (routing) | 102 | 11.313 ns | 42 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | 1 % |

All 10 slowest paths start at `b_r[33]` and end in `p_r[127]`.

**Interpretation.** `b_r[33]` belongs to the upper half b1. The path goes through the top-level pre-adder b1 + b0, then through the 33 × 33 block (`u_zm`): its own pre-adder, its 18 × 18 leaf, its two subtractions and its recombination. It then goes through the top-level subtractions and recombination into `p_r[127]`. The *pre-adder → multiply → subtract → recombine* chain therefore appears twice, once per recursion level, for 18 logic levels.

**Compared with 32-bit.** The clock period grew by 9.8 ns (16.872 → 26.691 ns). That is close to the 9.3 ns the first recursion level added on top of a 16-bit leaf, so each recursion level costs about 10 ns:

| Recursion levels | Clock period |
|---|---|
| 0 (16-bit leaf) | 7.5 ns |
| 1 (32-bit) | 16.9 ns |
| 2 (64-bit) | 26.7 ns |

**Compared with Architecture 4 (64-bit).** Karatsuba uses **18 % fewer logic elements** (8,454 → 6,901), against 8 % at 32 bits: the saving of one multiplication in four compounds with each level. But Fmax is 43 % lower (65.68 → 37.47 MHz), so latency is 75 % higher (30.5 → 53.4 ns). The area × latency product (368,513 LE·ns) is 43 % worse than Architecture 4's (257,847).

**Compared with Architectures 1–3 and 5 (64-bit).** Latency (53.4 ns) is well below the sequential designs (382.8 and 217.1 ns), the array (93.7 ns) and the pipelined design (93.3 ns). It uses 43 % less logic than the array (12,021) and 31 % less than the pipelined design (10,031). Its throughput (37.5 multiplications/µs) is about a third of the pipelined design's (117.8).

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
# WIDTH=64 ARCH=5 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### 128-bit multiplication (`WIDTH = 128`)

**Three recursion levels: 27 leaf multipliers. The design fits, at 96 % of the device: the only parallel design that fits at 128 bits.**

#### Resources

| Resource | Used | Available | Utilization |
|---|---|---|---|
| Total logic elements | 21,386 | 22,320 | **96 %** |
| Total registers | 514 | – | – |
| Total pins | 5 | 154 | 3 % |
| Total virtual pins | 512 | – | – |
| Total memory bits | 0 | 608,256 | 0 % |
| Embedded multiplier 9-bit elements | **0** | 132 | 0 % |
| Total PLLs | 0 | 4 | 0 % |

Breakdown by entity (Fitter Resource Utilization by Entity):

| Entity | Logic cells | Dedicated logic registers |
|---|---|---|
| `int_mult_top` | 21,386 (304) | 514 (514) |
| └ `mult_karatsuba:g_comb.g_kara.u_core` (128 × 128) | 21,152 (**521**) | 0 (0) |
| &nbsp;&nbsp;&nbsp;└ `u_z0` (64 × 64) | 6,812 (**361**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `u_z0`, `u_z2`, `u_zm` (32/33-bit blocks) | 2,096 (185), 2,093 (185), 2,262 (195) | 0 |
| &nbsp;&nbsp;&nbsp;└ `u_z2` (64 × 64) | 6,794 (**361**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `u_z0`, `u_z2`, `u_zm` (32/33-bit blocks) | 2,093 (185), 2,093 (185), 2,247 (195) | 0 |
| &nbsp;&nbsp;&nbsp;└ `u_zm` (65 × 65) | 7,025 (**371**) | 0 |
| &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;└ `u_z0`, `u_z2`, `u_zm` (32/33/34-bit blocks) | 2,093 (185), 2,257 (195), 2,304 (196) | 0 |

**Register count check.** All 514 registers are in `int_mult_top`: `a_r` (128) + `b_r` (128) + `p_r` (256) + `v1` + `v2` (2). The core has no registers.

**Structure check.** Three recursion levels: one 128-bit split into three 64/65-bit blocks, nine 32–34-bit blocks, and 27 Booth + Wallace leaves of 16–19 bits. The Karatsuba adders total 3,320 logic cells: 521 at the top level, 1,093 in the three 64/65-bit blocks, and 1,706 in the nine 32–34-bit blocks. They are 16 % of the core (7 % at 32 bits, 12 % at 64 bits); the 27 leaves make up the remaining 17,832 cells (84 %).

#### Timing

| Metric | Value |
|---|---|
| **Fmax** | **23.58 MHz** |
| Restricted Fmax | 23.58 MHz (limited by the logic) |
| Critical path delay (clock period at Fmax) | 42.406 ns |
| Setup slack at the 5 ns target | −37.406 ns (target not met; expected, since the target is deliberately tight) |
| Latency | 2 cycles (input register → output register) |
| **Latency (ns)** | **2 × 42.406 = 84.8 ns** |
| **Throughput** | **23.6 multiplications/µs** (one per cycle) |

#### Critical path

| Item | Value |
|---|---|
| From | `g_comb.a_r[69]` (input register in `int_mult_top`) |
| To | `g_comb.p_r[255]` (output register in `int_mult_top`) |
| Data delay | 42.678 ns |
| Clock skew | +0.277 ns |
| Number of logic levels | **23** |

Data-delay breakdown (Path #1, data arrival):

| Component | Count | Delay | Share |
|---|---|---|---|
| Cell (logic) | 207 | 24.494 ns | 57 % |
| IC (routing) | 206 | 17.985 ns | 42 % |
| uTco (register clock-to-output) | 1 | 0.199 ns | < 1 % |

All 10 slowest paths start at `a_r[69]` and end in `p_r[255]`.

**Interpretation.** `a_r[69]` belongs to the upper half a1. The path passes through the *pre-adder → multiply → subtract → recombine* chain three times, once per recursion level, for 23 logic levels. Each recursion level added to the clock period:

| Recursion levels | Clock period | Added by this level |
|---|---|---|
| 0 (16-bit leaf) | 7.5 ns | – |
| 1 (32-bit) | 16.9 ns | 9.3 ns |
| 2 (64-bit) | 26.7 ns | 9.8 ns |
| 3 (128-bit) | 42.4 ns | **15.7 ns** |

The third level cost more because its adders are the widest (128–256 bits, with longer carry chains), and because at 96 % utilization routing is harder: the longest single routing hop rose to 1.882 ns.

**Compared with Architecture 4 (128-bit).** Architecture 4 needed 32,716 logic elements (147 %) and did not fit. Karatsuba needs **35 % less** (21,386), which brings it within the device. The logic saving grew with every recursion level: 8 % at 32 bits, 18 % at 64 bits, 35 % at 128 bits.

**Compared with Architecture 2, the fastest design that fits at 128 bits up to now.** Latency is **84.8 ns against 674.5 ns: 8× faster**. Throughput is 23.6 against 1.48 multiplications/µs (16×). The cost is 40× the logic (21,386 against 535 logic elements), and an area × latency product about 5× worse (1,813,533 against 360,858 LE·ns).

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
# WIDTH=128 ARCH=5 : 2012 tests, 0 errors, latency=2 cycles -> PASS
```

### Summary across widths

| WIDTH | Logic elements | Registers | Memory bits | Emb. mult. | Fmax (MHz) | Latency (cycles) | Latency (ns) | Throughput (mult/µs) | Critical path | Simulation |
|---|---|---|---|---|---|---|---|---|---|---|
| 8 | 160 | 34 | 0 | 0 | 192.94 | 2 | 10.4 | 192.9 | `b_r[4]` → `p_r[15]` (identical to A4) | PASS (65,536 / 65,536) |
| 16 | 639 | 66 | 0 | 0 | 132.49 | 2 | 15.1 | 132.5 | `b_r[9]` → `p_r[31]` (identical to A4) | PASS (2,012 / 2,012) |
| 32 | 2,126 | 130 | 0 | 0 | 59.27 | 2 | 33.7 | 59.3 | `b_r[2]` → `p_r[62]` (1 recursion level) | PASS (2,012 / 2,012) |
| 64 | 6,901 | 258 | 0 | 0 | 37.47 | 2 | 53.4 | 37.5 | `b_r[33]` → `p_r[127]` (2 recursion levels) | PASS (2,012 / 2,012) |
| 128 | 21,386 (96 %) | 514 | 0 | 0 | 23.58 | 2 | 84.8 | 23.6 | `a_r[69]` → `p_r[255]` (3 recursion levels) | PASS (2,012 / 2,012) |

### Conclusions for the Karatsuba Multiplier

**Below 32 bits it is Architecture 4.** With `BASE = 16`, no split takes place at 8 and 16 bits, and the results are identical to Architecture 4 in every respect.

**The logic saving compounds with each recursion level.** Replacing four half-size multiplications with three saved 8 %, 18 % and 35 % of the logic against Architecture 4 at 32, 64 and 128 bits. The Karatsuba adders (pre-adders, subtractions and recombination) grow from 7 % to 16 % of the core, but never cancel the saving. At 128 bits the saving makes the difference between not fitting (Architecture 4, 147 %) and fitting (96 %).

**Every recursion level puts carry-propagate adders back on the critical path.** Each level adds a *pre-adder → multiply → subtract → recombine* chain in series, costing about 9–10 ns at the first two levels and 15.7 ns at the third. The path grows to 23 logic levels at 128 bits, and Fmax falls 40–43 % below Architecture 4's at 32 and 64 bits. The Wallace tree keeps carry-propagate adders off the critical path; Karatsuba's recombination brings them back.

**Overall.** A trade of speed for area that pays off only when area is the hard limit. At 32 and 64 bits Architecture 4 is faster and more efficient. At 128 bits on this device, Karatsuba is the only way to get a single-pass parallel multiplier, with 8× lower latency and 16× higher throughput than the best sequential design. A Karatsuba design with pipeline registers between recursion levels would recover much of the lost clock speed.

## Final comparison of all six architectures

**Latency (ns, lower is better)**

| WIDTH | A1 Shift-and-add | A2 Radix-4 Booth | A3 CSA array | A4 Booth + Wallace | A5 Pipelined B + W | A6 Karatsuba |
|---|---|---|---|---|---|---|
| 8 | 25.8 | 21.1 | 12.0 | **10.4** | 18.5 | **10.4** |
| 16 | 56.2 | 40.8 | 24.3 | **15.1** | 27.9 | **15.1** |
| 32 | 144.0 | 82.3 | 47.4 | **20.2** | 45.5 | 33.7 |
| 64 | 382.8 | 217.1 | 93.7 | **30.5** | 93.3 | 53.4 |
| 128 | 1,202.0 | 674.5 | does not fit | does not fit | does not fit | **84.8** |

**Throughput (multiplications/µs, higher is better)**

| WIDTH | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|
| 8 | 38.7 | 47.4 | 167.1 | 192.9 | **323.7** | 192.9 |
| 16 | 17.8 | 24.5 | 82.5 | 132.5 | **286.9** | 132.5 |
| 32 | 6.9 | 12.2 | 42.2 | 98.9 | **197.8** | 59.3 |
| 64 | 2.6 | 4.6 | 21.3 | 65.7 | **117.8** | 37.5 |
| 128 | 0.83 | 1.48 | does not fit | does not fit | does not fit | **23.6** |

**Logic elements (lower is better; device capacity 22,320)**

| WIDTH | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|
| 8 | **36** | 47 | 160 | 160 | 207 | 160 |
| 16 | **60** | 85 | 700 | 639 | 772 | 639 |
| 32 | **109** | 150 | 2,951 | 2,317 | 2,739 | 2,126 |
| 64 | **206** | 273 | 12,021 | 8,454 | 10,031 | 6,901 |
| 128 | **399** | 535 | 48,777 (219 %) | 32,716 (147 %) | 38,154 (171 %) | 21,386 (96 %) |

**Registers**

| WIDTH | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|
| 8 | **30** | 33 | 34 | 34 | 200 | 34 |
| 16 | **55** | 58 | 66 | 66 | 676 | 66 |
| 32 | **104** | 107 | 130 | 130 | 2,281 | 130 |
| 64 | **201** | 204 | 258 | 258 | 8,082 | 258 |
| 128 | **394** | 397 | 514 | 514 | 30,089 | 514 |

**Area × latency (LE·ns, lower is better)**

| WIDTH | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|
| 8 | **929** | 992 | 1,920 | 1,664 | 3,830 | 1,664 |
| 16 | **3,372** | 3,468 | 17,010 | 9,649 | 21,539 | 9,649 |
| 32 | 15,696 | **12,345** | 139,877 | 46,803 | 124,625 | 71,646 |
| 64 | 78,857 | **59,268** | 1,126,368 | 257,847 | 935,892 | 368,513 |
| 128 | 479,598 | **360,858** | – | – | – | 1,813,533 |

**Throughput per LE (multiplications/µs per LE, higher is better)**

| WIDTH | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|
| 8 | 1.08 | 1.01 | 1.04 | 1.21 | **1.56** | 1.21 |
| 16 | 0.30 | 0.29 | 0.12 | 0.21 | **0.37** | 0.21 |
| 32 | 0.064 | **0.081** | 0.014 | 0.043 | 0.072 | 0.028 |
| 64 | 0.013 | **0.017** | 0.002 | 0.008 | 0.012 | 0.005 |
| 128 | 0.0021 | **0.0028** | – | – | – | 0.0011 |

No design used any memory bits or embedded multipliers at any width: every result comes from the hand-built structures, not from multipliers inferred by Quartus.

### Findings

- **Lowest latency:** Architecture 4 at 8–64 bits (identical to Architecture 6 at 8 and 16 bits). At 128 bits, Architecture 6 is the only parallel design that fits and the fastest by far.
- **Highest throughput:** Architecture 5 at 8–64 bits; Architecture 6 at 128 bits.
- **Lowest logic cost:** Architecture 1 at every width, with linear growth.
- **Most efficient:** by area × latency, Architecture 1 at 8 and 16 bits and Architecture 2 from 32 bits on. By throughput per LE, Architecture 5 at 8 and 16 bits and Architecture 2 from 32 bits on.
- **Scaling.** Sequential designs grow linearly in logic, and their latency grows roughly with WIDTH². Parallel designs grow with WIDTH² in logic: of these, the array has linear delay and the Wallace tree logarithmic delay plus a linear final adder. Karatsuba trades back some of that logic for longer delay.
- **What limits each design's clock:** one carry chain on the dedicated carry logic (A1, A2); WIDTH rows of LUT-based adders over general routing (A3); the Booth encoder, about log(WIDTH) tree levels and a 2 × WIDTH-bit final adder (A4); the slowest pipeline stage, the final adder from 32 bits on (A5); a chain of carry-propagate adders at every recursion level (A6).

### Final Architecture Selection

**(i) Performance (latency).** Use **Architecture 4 (Radix-4 Booth + Wallace tree)** up to 64 bits, and **Architecture 6 (Karatsuba)** at 128 bits on this device. Where throughput matters more than latency, use **Architecture 5 (pipelined Booth + Wallace)** up to 64 bits.

**(ii) Logic resources (cost).** Use **Architecture 1 (Sequential shift-and-add)** at every width. For a good balance of cost and speed from 32 bits on, use **Architecture 2 (Sequential radix-4 Booth)**: it is about 43 % faster than Architecture 1 for about a third more logic, and the most efficient design overall at those widths.

| Goal | 8–16 bits | 32–64 bits | 128 bits (this device) |
|---|---|---|---|
| Lowest latency | A4 | A4 | A6 |
| Highest throughput | A5 | A5 | A6 |
| Lowest logic cost | A1 | A1 | A1 |
| Best balance | A1 | A2 | A2 |
