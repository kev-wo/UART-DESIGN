# Seven-segment counter display (bonus, sections 6.2.3 and 7.2)

## Purpose
Shows the current value of the 4-bit traffic-light counter (0..15) in **decimal** on two digits of the
Nexys A7 multiplexed seven-segment display: **AN0 = ones digit (BCD1)**, **AN4 = tens digit (BCD2)**.
The display reads `00` .. `15` (the tens digit is shown even when it is 0).

All eight digits share the cathodes CA..CG, so only one digit can be lit at a time. A free-running
refresh counter alternates AN0 and AN4 fast enough that the eye sees both digits lit.
Anodes and cathodes are **active low**.

## Block description
Entity `seg_display` (`src/seg_display.vhd`), purely structural:

| Sub-block | Function |
|---|---|
| `counterN` (N = REFRESH_BIT+1 = 17, en = 1, clr = 0, inc = 1) | free-running refresh counter, `s = q(16)` |
| `inv` | `s'` |
| `bin2bcd4` | `value` -> `tens` (1 bit), `ones` (4 bits); `bcd1 = ones`, `bcd2 = "000" & tens` |
| `mux2_4` | digit = ones when `s = 0`, tens when `s = 1` |
| `seg7_dec` | digit -> `seg` = CA..CG (active low) |

Anodes: `an(0) = s` (AN0 on while s = 0), `an(4) = s'` (AN4 on while s = 1), all other anodes `'1'` (off).

![datapath](img/display_datapath.png)

## Interface

| Port | Dir | Width | Description |
|---|---|---|---|
| `clk` | in | 1 | 100 MHz clock |
| `reset` | in | 1 | active-high asynchronous reset |
| `value` | in | 4 | counter value, 0..15 |
| `bcd1` | out | 4 | ones digit (AN0) |
| `bcd2` | out | 4 | tens digit (AN4), `"000" & tens` |
| `seg` | out | 7 | CA..CG, active low, `seg(0)` = CA |
| `an` | out | 8 | AN7..AN0, active low; only AN0 / AN4 are ever 0 |

Generic `REFRESH_BIT` (default 16) selects the refresh-counter bit used as digit select.

## Refresh rate
The select bit is bit 16 of a 17-bit counter, so it toggles every $2^{16}$ clocks and has period $2^{17}$ clocks:

$$f_{refresh} = \frac{100\,\text{MHz}}{2^{17}} = \frac{10^8}{131072} \approx 763\ \text{Hz}$$

Each digit is lit for half a period:

$$t_{digit} = \frac{2^{16}}{100\,\text{MHz}} = 655.36\ \mu\text{s}, \qquad
f_{per\,digit} = \frac{f_{refresh}}{2} \approx 381\ \text{Hz}$$

The per-digit rate is well above the flicker limit (about 60 Hz) and in the usual 1 ms to 16 ms refresh guideline of the board reference manual.

![timing](img/display_timing.png)

*(Figure generated from the GHDL simulation, value = 12, `REFRESH_BIT = 2` so the toggling is visible.)*

## Boolean equations

### bin2bcd4 (inputs $b_3 b_2 b_1 b_0$, value 0..15 = $10t + o$)

$$t = b_3 (b_2 + b_1) = b_3 b_2 + b_3 b_1$$
$$o_0 = b_0$$
$$o_1 = \overline{b_3}\, b_1 + b_3 b_2 \overline{b_1}$$
$$o_2 = b_2 (\overline{b_3} + b_1) = \overline{b_3}\, b_2 + b_2 b_1$$
$$o_3 = b_3 \overline{b_2}\, \overline{b_1}$$

![bin2bcd4 K-maps](img/display_kmap_bin2bcd4.png)

### seg7_dec (inputs $d_3 d_2 d_1 d_0$, outputs active low: $y = 1$ means segment off)
Inputs 10..15 are don't-cares. The equations below are exactly the product terms implemented in `src/seg7_dec.vhd`
(each verified against the truth table by `scripts/display/gen_kmaps.py`).

$$y_a = d_2 \overline{d_1}\, \overline{d_0} + \overline{d_3}\, \overline{d_2}\, \overline{d_1}\, d_0$$
$$y_b = d_2 \overline{d_1}\, d_0 + d_2 d_1 \overline{d_0}$$
$$y_c = \overline{d_2}\, d_1 \overline{d_0}$$
$$y_d = d_2 d_1 d_0 + d_2 \overline{d_1}\, \overline{d_0} + \overline{d_3}\, \overline{d_2}\, \overline{d_1}\, d_0$$
$$y_e = d_0 + d_2 \overline{d_1}$$
$$y_f = d_1 d_0 + \overline{d_2}\, d_1 + \overline{d_3}\, \overline{d_2}\, d_0$$
$$y_g = d_2 d_1 d_0 + \overline{d_3}\, \overline{d_2}\, \overline{d_1}$$

Notes: groups are drawn exactly as implemented. The terms use the don't-cares where it helps (e.g. $y_c$ and the $d_2 \overline{d_1}$ groups
reach into inputs 10..15). A 4-literal term such as $\overline{d_3}\,\overline{d_2}\,\overline{d_1}\,d_0$ (digit 1) cannot be shortened because none of its
neighbouring cells is a don't-care.

![seg7_dec K-maps](img/display_kmap_seg7.png)

## Pin mapping (constraints, all LVCMOS33)

| Signal | Pin | Signal | Pin |
|---|---|---|---|
| CA (`seg(0)`) | T10 | AN0 | J17 |
| CB (`seg(1)`) | R10 | AN4 | P14 |
| CC (`seg(2)`) | K16 | AN1-3, AN5-7 | driven `'1'` (off) |
| CD (`seg(3)`) | K13 | | |
| CE (`seg(4)`) | P15 | | |
| CF (`seg(5)`) | T11 | | |
| CG (`seg(6)`) | L18 | | |

## Test result
`sim/run_display.sh` (GHDL, `--std=08`, work dir `sim/build_display`) runs `sim/tb_seg_display.vhd`, which

* checks `seg7_dec` for digits 0..9 and `bin2bcd4` for 0..15 exhaustively,
* sweeps `value` 0..15 with `REFRESH_BIT = 2`, observes both digit phases, decodes the active-low segment pattern,
  checks AN0/AN4 are complementary, the other six anodes stay `'1'`, and `bcd1`/`bcd2`.

Result: `PASSED: tb_seg_display (seg7_dec 0..9, bin2bcd4 0..15, seg_display 0..15)`
